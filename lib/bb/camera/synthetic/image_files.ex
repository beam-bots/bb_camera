# SPDX-FileCopyrightText: 2026 James Harton
#
# SPDX-License-Identifier: Apache-2.0

defmodule BB.Camera.Synthetic.ImageFiles do
  @moduledoc false

  alias BB.Error.Invalid.Camera.UnreadableImage

  # evision is optional and looked for when a camera starts, not when this
  # module compiles, so adding it to a project that already built bb_camera
  # works without forcing bb_camera to recompile. A build without it would
  # otherwise have the compiler and dialyzer warn about every call to it,
  # which `evision_available?/0` guards at runtime. Dialyzer's option has to
  # name the calling functions: it ignores `:no_unknown` set for a module.
  @compile {:no_warn_undefined, [Evision, Evision.Constant, Evision.Mat]}
  @dialyzer {:no_unknown, [decode: 1, to_i420: 3]}

  @type file :: Path.t() | {atom(), Path.t()}

  @doc """
  Whether `evision`, which decodes the images, is loaded.
  """
  @spec evision_available?() :: boolean()
  def evision_available?, do: Code.ensure_loaded?(Evision)

  @doc """
  Decode `files` into `:I420` frames, all at one size.

  A side given as `nil` is taken from the first image, rounded down to even.
  Needs `evision`; check `evision_available?/0` first.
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
         %{shape: _} = image <- Evision.imdecode(data, Evision.Constant.cv_IMREAD_COLOR()) do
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
