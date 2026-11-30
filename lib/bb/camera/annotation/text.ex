# SPDX-FileCopyrightText: 2026 James Harton
#
# SPDX-License-Identifier: Apache-2.0

defmodule BB.Camera.Annotation.Text do
  @moduledoc """
  A text label: Foxglove's `TextAnnotation`.

  `position` is the label's bottom-left corner, and `font_size` is in pixels of
  the layer's frame, so a label scales with the picture it's on. See
  `BB.Camera.Annotation.Types` for points and colours. Foxglove's
  per-annotation timestamp and metadata are left out.
  """

  alias BB.Camera.Annotation.Types

  defstruct [:position, :text, :text_color, :background_color, font_size: 12.0]

  @type t :: %__MODULE__{
          position: Types.point(),
          text: String.t(),
          text_color: Types.color(),
          background_color: Types.color() | nil,
          font_size: number()
        }

  @schema [
    position: [
      type: {:custom, Types, :validate_point, []},
      required: true,
      doc: "The bottom-left corner of the label, `{x, y}` in pixels"
    ],
    text: [type: :string, required: true, doc: "What the label says"],
    text_color: [
      type: {:custom, Types, :validate_required_color, []},
      required: true,
      doc: "The colour of the text"
    ],
    background_color: [
      type: {:custom, Types, :validate_color, []},
      default: nil,
      doc: "The colour behind the text"
    ],
    font_size: [
      type: {:custom, Types, :validate_positive, []},
      default: 12.0,
      doc: "Font size in pixels"
    ]
  ]

  @doc "Build a text annotation."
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
      {:ok, text} -> text
      {:error, error} -> raise error
    end
  end
end
