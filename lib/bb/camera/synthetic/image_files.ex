# SPDX-FileCopyrightText: 2026 James Harton
#
# SPDX-License-Identifier: Apache-2.0

# evision is optional, so this module has two definitions: one that decodes
# with it, and one that reports it missing. Choosing at compile time keeps
# `BB.Camera.Synthetic` free of calls to a module that may not exist.
if Code.ensure_loaded?(Evision) do
  defmodule BB.Camera.Synthetic.ImageFiles do
    @moduledoc false

    alias BB.Error.Invalid.Camera.UnreadableImage

    @type file :: Path.t() | {atom(), Path.t()}

    @doc """
    Decode `files` into `:I420` frames, all at one size.

    A side given as `nil` is taken from the first image, rounded down to even.
    """
    @spec load([file, ...], pos_integer() | nil, pos_integer() | nil) ::
            {:ok, [binary()], pos_integer(), pos_integer()} | {:error, UnreadableImage.t()}
    def load(files, width, height) do
      with {:ok, images} <- decode_all(files) do
        {first_height, first_width, _channels} = hd(images).shape
        width = width || round_down_to_even(first_width)
        height = height || round_down_to_even(first_height)
        {:ok, Enum.map(images, &to_i420(&1, width, height)), width, height}
      end
    end

    defp decode_all(files) do
      Enum.reduce_while(files, {:ok, []}, fn file, {:ok, images} ->
        case decode(file) do
          {:ok, image} -> {:cont, {:ok, images ++ [image]}}
          {:error, error} -> {:halt, {:error, error}}
        end
      end)
    end

    # IMREAD_COLOR always yields three-channel BGR: alpha is dropped and
    # greyscale is expanded, which is what a camera frame would hold.
    defp decode(file) do
      with {:ok, path} <- resolve(file),
           {:ok, data} <- read(file, path),
           %Evision.Mat{} = image <- Evision.imdecode(data, Evision.Constant.cv_IMREAD_COLOR()) do
        {:ok, image}
      else
        {:error, %UnreadableImage{} = error} ->
          {:error, error}

        {:error, _decode_error} ->
          {:error, UnreadableImage.exception(file: file, reason: :not_an_image)}
      end
    end

    defp resolve({app, path}) do
      case :code.priv_dir(app) do
        {:error, :bad_name} ->
          {:error,
           UnreadableImage.exception(file: {app, path}, reason: {:unknown_application, app})}

        priv_dir ->
          {:ok, Path.join(priv_dir, path)}
      end
    end

    defp resolve(path), do: {:ok, path}

    defp read(file, path) do
      case File.read(path) do
        {:ok, data} -> {:ok, data}
        {:error, reason} -> {:error, UnreadableImage.exception(file: file, reason: reason)}
      end
    end

    defp to_i420(image, width, height) do
      image
      |> Evision.resize({width, height})
      |> Evision.cvtColor(Evision.Constant.cv_COLOR_BGR2YUV_I420())
      |> Evision.Mat.to_binary()
    end

    defp round_down_to_even(side), do: div(side, 2) * 2
  end
else
  defmodule BB.Camera.Synthetic.ImageFiles do
    @moduledoc false

    alias BB.Error.Invalid.Camera.MissingDependency

    @spec load(list(), pos_integer() | nil, pos_integer() | nil) ::
            {:error, MissingDependency.t()}
    def load(_files, _width, _height) do
      {:error, MissingDependency.exception(option: :frames_from_files, dependency: :evision)}
    end
  end
end
