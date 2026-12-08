# SPDX-FileCopyrightText: 2026 James Harton
#
# SPDX-License-Identifier: Apache-2.0

defmodule BB.Camera.Annotation.Polygon do
  @moduledoc """
  A filled region that may have holes: an outer ring and any number of rings
  inside it.

  Each ring is a closed list of at least three points, the first not repeated
  at the end. The region is filled by the even-odd rule, so a ring inside the
  outer ring cuts a hole, a ring inside that hole fills again, and so on;
  which way round each ring runs doesn't matter. That is what a
  segmentation's regions need - grass with a rock in it, and a puddle on the
  rock - and what `BB.Camera.Annotation.Points`' `:line_loop`, which fills
  everything inside its one ring, can't draw.

  `fill_color` fills the region, `outline_color` strokes every ring, and
  `thickness` is the stroke's width in pixels of the layer's frame. See
  `BB.Camera.Annotation.Types` for points and colours.

  Foxglove's `ImageAnnotations` has no equivalent; this is a Beam Bots
  addition.
  """

  alias BB.Camera.Annotation.Types

  defstruct [:rings, :outline_color, :fill_color, thickness: 1.0]

  @type ring :: [Types.point()]

  @type t :: %__MODULE__{
          rings: [ring(), ...],
          outline_color: Types.color() | nil,
          fill_color: Types.color() | nil,
          thickness: number()
        }

  @schema [
    rings: [
      type: {:custom, __MODULE__, :validate_rings, []},
      required: true,
      doc: "The outer ring, then its holes; each at least three `{x, y}` points in pixels"
    ],
    outline_color: [
      type: {:custom, Types, :validate_color, []},
      default: nil,
      doc: "The colour of every ring's outline"
    ],
    fill_color: [
      type: {:custom, Types, :validate_color, []},
      default: nil,
      doc: "The colour of the region, holes excepted"
    ],
    thickness: [
      type: {:custom, Types, :validate_non_negative, []},
      default: 1.0,
      doc: "Outline width, in pixels"
    ]
  ]

  @doc "Build a polygon."
  @spec new(keyword()) :: {:ok, t()} | {:error, term()}
  def new(opts) do
    with {:ok, opts} <- Spark.Options.validate(opts, @schema) do
      {:ok, struct(__MODULE__, opts)}
    end
  end

  @doc "Like `new/1`, but raises."
  @spec new!(keyword()) :: t()
  def new!(opts) do
    case new(opts) do
      {:ok, polygon} -> polygon
      {:error, error} -> raise error
    end
  end

  @doc false
  @spec validate_rings(term()) :: {:ok, [ring(), ...]} | {:error, String.t()}
  def validate_rings([_ | _] = rings) do
    rings
    |> Enum.with_index()
    |> Enum.find_value({:ok, rings}, fn {ring, index} -> ring_error(ring, index) end)
  end

  def validate_rings(rings),
    do: {:error, "expected a non-empty list of rings, got: #{inspect(rings)}"}

  defp ring_error(ring, index) when is_list(ring) and length(ring) >= 3 do
    case Types.validate_points(ring) do
      {:ok, _ring} -> nil
      {:error, message} -> {:error, "ring #{index}: #{message}"}
    end
  end

  defp ring_error(ring, index),
    do:
      {:error,
       "expected ring #{index} to be a list of at least three points, got: #{inspect(ring)}"}
end
