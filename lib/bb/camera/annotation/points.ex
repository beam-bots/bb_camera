# SPDX-FileCopyrightText: 2026 James Harton
#
# SPDX-License-Identifier: Apache-2.0

defmodule BB.Camera.Annotation.Points do
  @moduledoc """
  Points, or lines through them: Foxglove's `PointsAnnotation`.

  `type` says how `points` are drawn:

  - `:points` - each point on its own, as a dot `thickness` across in
    `outline_color`;
  - `:line_strip` - a line from each point to the next;
  - `:line_loop` - the same, closed back to the first point: a polygon, filled
    with `fill_color` if it has one;
  - `:line_list` - separate segments, between the first and second points,
    the third and fourth, and so on.

  Lines are `thickness` pixels wide, in pixels of the layer's frame. See
  `BB.Camera.Annotation.Types` for points and colours.

  Foxglove's per-point `outline_colors`, its per-annotation timestamp and its
  metadata are left out: the whole layer has one capture time, in its
  message's envelope.
  """

  alias BB.Camera.Annotation.Types

  defstruct [:type, :points, :outline_color, :fill_color, thickness: 1.0]

  @type kind :: :points | :line_strip | :line_loop | :line_list

  @type t :: %__MODULE__{
          type: kind(),
          points: [Types.point()],
          outline_color: Types.color() | nil,
          fill_color: Types.color() | nil,
          thickness: number()
        }

  @schema [
    type: [
      type: {:in, [:points, :line_strip, :line_loop, :line_list]},
      required: true,
      doc: "How the points are drawn"
    ],
    points: [
      type: {:custom, Types, :validate_points, []},
      required: true,
      doc: "`{x, y}` positions in pixels"
    ],
    outline_color: [
      type: {:custom, Types, :validate_color, []},
      default: nil,
      doc: "The colour of the lines, or of the dots for `:points`"
    ],
    fill_color: [
      type: {:custom, Types, :validate_color, []},
      default: nil,
      doc: "The colour inside a `:line_loop`"
    ],
    thickness: [
      type: {:custom, Types, :validate_non_negative, []},
      default: 1.0,
      doc: "Line width, or dot diameter for `:points`, in pixels"
    ]
  ]

  @doc "Build a points annotation."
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
      {:ok, points} -> points
      {:error, error} -> raise error
    end
  end
end
