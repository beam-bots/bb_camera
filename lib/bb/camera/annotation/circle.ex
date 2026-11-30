# SPDX-FileCopyrightText: 2026 James Harton
#
# SPDX-License-Identifier: Apache-2.0

defmodule BB.Camera.Annotation.Circle do
  @moduledoc """
  A circle: Foxglove's `CircleAnnotation`.

  Sizes are in pixels of the layer's frame. See `BB.Camera.Annotation.Types`
  for points and colours. Foxglove's per-annotation timestamp and metadata are
  left out.
  """

  alias BB.Camera.Annotation.Types

  defstruct [:position, :diameter, :outline_color, :fill_color, thickness: 1.0]

  @type t :: %__MODULE__{
          position: Types.point(),
          diameter: number(),
          outline_color: Types.color() | nil,
          fill_color: Types.color() | nil,
          thickness: number()
        }

  @schema [
    position: [
      type: {:custom, Types, :validate_point, []},
      required: true,
      doc: "The centre, `{x, y}` in pixels"
    ],
    diameter: [
      type: {:custom, Types, :validate_positive, []},
      required: true,
      doc: "Diameter in pixels"
    ],
    outline_color: [
      type: {:custom, Types, :validate_color, []},
      default: nil,
      doc: "The colour of the outline"
    ],
    fill_color: [
      type: {:custom, Types, :validate_color, []},
      default: nil,
      doc: "The colour inside it"
    ],
    thickness: [
      type: {:custom, Types, :validate_non_negative, []},
      default: 1.0,
      doc: "Outline width in pixels"
    ]
  ]

  @doc "Build a circle annotation."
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
      {:ok, circle} -> circle
      {:error, error} -> raise error
    end
  end
end
