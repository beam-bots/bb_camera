# SPDX-FileCopyrightText: 2026 James Harton
#
# SPDX-License-Identifier: Apache-2.0

defmodule BB.Camera.Annotation.Types do
  @moduledoc """
  The values annotation primitives are built from.

  ## Points

  A point is an `{x, y}` tuple of numbers in pixels of the frame the layer
  describes, `x` rightwards and `y` downwards. The origin is the top-left
  *corner* of the top-left pixel, as in Foxglove's `ImageAnnotations`, so a
  frame `width` pixels wide spans `0..width` and the centre of the top-left
  pixel is `{0.5, 0.5}`. A producer whose coordinates put whole numbers at
  pixel centres, as OpenCV's do, adds `0.5` to each.

  `bb` has no 2D point type, and `BB.Message.Vision.Fiducials` already uses
  plain tuples for the same reason: a `BB.Math.Vec3` would claim metres.

  ## Colours

  A colour is `%{red: r, green: g, blue: b, alpha: a}`, each channel a number
  from `0` to `1` - the shape `bb` uses for a link's material colour, and the
  range Foxglove's `Color` uses. `nil` where a colour is optional means that
  part isn't drawn.
  """

  alias BB.Dsl.Color

  @type point :: {number(), number()}

  @type color :: %{red: number(), green: number(), blue: number(), alpha: number()}

  @channels [:red, :green, :blue, :alpha]

  @doc false
  @spec validate_color(term()) :: {:ok, color() | nil} | {:error, String.t()}
  def validate_color(nil), do: {:ok, nil}

  def validate_color(%{} = color) when map_size(color) == length(@channels) do
    Enum.reduce_while(@channels, {:ok, color}, fn channel, ok ->
      with {:ok, value} <- Map.fetch(color, channel),
           {:ok, _value} <- Color.validate(value) do
        {:cont, ok}
      else
        :error -> {:halt, color_error(color)}
        {:error, message} -> {:halt, {:error, "#{channel}: #{message}"}}
      end
    end)
  end

  def validate_color(color), do: color_error(color)

  @doc false
  @spec validate_required_color(term()) :: {:ok, color()} | {:error, String.t()}
  def validate_required_color(nil), do: color_error(nil)
  def validate_required_color(color), do: validate_color(color)

  @doc false
  @spec validate_point(term()) :: {:ok, point()} | {:error, String.t()}
  def validate_point({x, y} = point) when is_number(x) and is_number(y), do: {:ok, point}

  def validate_point(point),
    do: {:error, "expected an {x, y} tuple of numbers, got: #{inspect(point)}"}

  @doc false
  @spec validate_points(term()) :: {:ok, [point()]} | {:error, String.t()}
  def validate_points(points) when is_list(points) do
    case Enum.find_index(points, &match?({:error, _}, validate_point(&1))) do
      nil ->
        {:ok, points}

      index ->
        {:error,
         "expected element #{index} to be an {x, y} tuple of numbers, " <>
           "got: #{inspect(Enum.at(points, index))}"}
    end
  end

  def validate_points(points), do: {:error, "expected a list of points, got: #{inspect(points)}"}

  @doc false
  @spec validate_non_negative(term()) :: {:ok, number()} | {:error, String.t()}
  def validate_non_negative(value) when is_number(value) and value >= 0, do: {:ok, value}

  def validate_non_negative(value),
    do: {:error, "expected a non-negative number, got: #{inspect(value)}"}

  @doc false
  @spec validate_positive(term()) :: {:ok, number()} | {:error, String.t()}
  def validate_positive(value) when is_number(value) and value > 0, do: {:ok, value}

  def validate_positive(value),
    do: {:error, "expected a positive number, got: #{inspect(value)}"}

  defp color_error(color) do
    {:error,
     "expected a colour as %{red: r, green: g, blue: b, alpha: a}, got: #{inspect(color)}"}
  end
end
