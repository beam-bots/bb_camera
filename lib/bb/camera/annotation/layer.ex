# SPDX-FileCopyrightText: 2026 James Harton
#
# SPDX-License-Identifier: Apache-2.0

defmodule BB.Camera.Annotation.Layer do
  @moduledoc """
  What a viewer draws over a camera's video for one message.

  Every coordinate in `primitives` is in pixels of a frame `width` by `height`,
  the frame the message describes - not the size the video happens to be
  displayed at, which the viewer scales to. Primitives are drawn in order, so
  a later one is on top of an earlier one.

  `lifetime` is how long the layer stays up with nothing newer to replace it,
  counted from the message's capture time, or `:infinity` to stay until
  replaced. A layer with no primitives clears what was there. See
  `BB.Camera.Annotation` for how a viewer treats a layer.

  The primitives follow Foxglove's `ImageAnnotations`: `BB.Camera.Annotation.Points`,
  `BB.Camera.Annotation.Circle` and `BB.Camera.Annotation.Text`. Foxglove keeps
  them in a list per kind and draws the kinds in a fixed order; one list
  here lets the implementation choose what goes on top.
  `BB.Camera.Annotation.Polygon`, a filled region with holes, is a Beam Bots
  addition that Foxglove has no equivalent for.
  """

  import BB.Unit
  import BB.Unit.Option

  alias BB.Camera.Annotation.{Circle, Points, Polygon, Text}

  defstruct [:width, :height, :lifetime, primitives: []]

  @type primitive :: Points.t() | Polygon.t() | Circle.t() | Text.t()

  @type t :: %__MODULE__{
          width: pos_integer(),
          height: pos_integer(),
          lifetime: Localize.Unit.t() | :infinity,
          primitives: [primitive()]
        }

  @schema [
    width: [type: :pos_integer, required: true, doc: "Width of the frame, in pixels"],
    height: [type: :pos_integer, required: true, doc: "Height of the frame, in pixels"],
    lifetime: [
      type: {:or, [unit_type(compatible: :second, min: ~u(0 second)), {:in, [:infinity]}]},
      required: true,
      doc: "How long the layer is shown after capture without a newer one, or `:infinity`"
    ],
    primitives: [
      type:
        {:list,
         {:or, [{:struct, Points}, {:struct, Polygon}, {:struct, Circle}, {:struct, Text}]}},
      default: [],
      doc: "What to draw, bottom first; none clears the layer"
    ]
  ]

  @doc "Build a layer."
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
      {:ok, layer} -> layer
      {:error, error} -> raise error
    end
  end
end
