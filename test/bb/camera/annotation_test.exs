# SPDX-FileCopyrightText: 2026 James Harton
#
# SPDX-License-Identifier: Apache-2.0

defmodule BB.Camera.AnnotationTest do
  use ExUnit.Case, async: true

  import BB.Unit

  alias BB.Camera.Annotation
  alias BB.Camera.Annotation.{Circle, Layer, Points, Text}
  alias Spark.Options.ValidationError

  defmodule Sighting do
    @moduledoc false
    defstruct [:at]

    defimpl BB.Camera.Annotation do
      alias BB.Camera.Annotation.{Circle, Layer}

      def layer(sighting) do
        Layer.new!(
          width: 640,
          height: 480,
          lifetime: :infinity,
          primitives: [
            Circle.new!(position: sighting.at, diameter: 10)
          ]
        )
      end
    end
  end

  defmodule Unannotated do
    @moduledoc false
    defstruct []
  end

  @red %{red: 1.0, green: 0.0, blue: 0.0, alpha: 1.0}

  describe "the protocol" do
    test "draws a payload that implements it" do
      assert %Layer{primitives: [%Circle{position: {1.0, 2.0}}]} =
               Annotation.layer(%Sighting{at: {1.0, 2.0}})
    end

    test "says which payloads can be drawn" do
      assert Annotation.impl_for(%Sighting{at: {0, 0}})
      refute Annotation.impl_for(%Unannotated{})
    end

    test "a camera's own lifecycle payloads aren't drawn" do
      refute Annotation.impl_for(%BB.Message.Camera.BeginCapture{})
      refute Annotation.impl_for(%BB.Message.Camera.CaptureState{})
    end
  end

  describe "a layer" do
    test "has a frame size, a lifetime and primitives" do
      polygon = Points.new!(type: :line_loop, points: [{0, 0}, {10, 0}, {10, 10}])

      assert {:ok, %Layer{width: 640, height: 480, lifetime: lifetime, primitives: [^polygon]}} =
               Layer.new(
                 width: 640,
                 height: 480,
                 lifetime: ~u(100 millisecond),
                 primitives: [polygon]
               )

      assert lifetime == ~u(100 millisecond)
    end

    test "can live until it is replaced" do
      assert {:ok, %Layer{lifetime: :infinity}} =
               Layer.new(width: 1, height: 1, lifetime: :infinity)
    end

    test "with no primitives is empty, which clears it" do
      assert {:ok, %Layer{primitives: []}} =
               Layer.new(width: 1, height: 1, lifetime: ~u(1 second))
    end

    test "needs a lifetime that is a duration" do
      assert {:error, %ValidationError{key: :lifetime}} =
               Layer.new(width: 1, height: 1, lifetime: ~u(1 meter))

      assert {:error, %ValidationError{key: :lifetime}} =
               Layer.new(width: 1, height: 1, lifetime: ~u(-1 second))

      assert {:error, %ValidationError{key: :lifetime}} = Layer.new(width: 1, height: 1)
    end

    test "refuses anything that isn't a primitive" do
      assert {:error, %ValidationError{key: :primitives}} =
               Layer.new(width: 1, height: 1, lifetime: :infinity, primitives: [%{x: 1}])
    end

    test "needs a frame size" do
      assert {:error, %ValidationError{key: :width}} =
               Layer.new(width: 0, height: 1, lifetime: :infinity)
    end

    test "new!/1 raises on what new/1 refuses" do
      assert_raise ValidationError, fn -> Layer.new!(width: 1, height: 1) end
    end
  end

  describe "points" do
    test "default to a thin line in no colour" do
      assert {:ok, %Points{thickness: 1.0, outline_color: nil, fill_color: nil}} =
               Points.new(type: :points, points: [{1, 2}])
    end

    test "are drawn one of Foxglove's four ways" do
      for type <- [:points, :line_strip, :line_loop, :line_list] do
        assert {:ok, %Points{type: ^type}} = Points.new(type: type, points: [])
      end

      assert {:error, %ValidationError{key: :type}} = Points.new(type: :polygon, points: [])
    end

    test "must be {x, y} pairs of numbers" do
      assert {:error, %ValidationError{key: :points, message: message}} =
               Points.new(type: :points, points: [{1, 2}, {1, :two}])

      assert message =~ "element 1"
    end

    test "take colours as red, green, blue and alpha from 0 to 1" do
      assert {:ok, %Points{outline_color: outline_color}} =
               Points.new(type: :points, points: [], outline_color: @red)

      assert outline_color == @red

      assert {:error, %ValidationError{key: :fill_color}} =
               Points.new(type: :points, points: [], fill_color: %{@red | red: 2})

      assert {:error, %ValidationError{key: :fill_color}} =
               Points.new(type: :points, points: [], fill_color: Map.delete(@red, :alpha))

      assert {:error, %ValidationError{key: :fill_color}} =
               Points.new(type: :points, points: [], fill_color: "red")
    end

    test "refuse a negative thickness" do
      assert {:error, %ValidationError{key: :thickness}} =
               Points.new(type: :points, points: [], thickness: -1)
    end
  end

  describe "a circle" do
    test "has a centre and a diameter" do
      assert {:ok, %Circle{position: {5, 5}, diameter: 4, thickness: 1.0}} =
               Circle.new(position: {5, 5}, diameter: 4)
    end

    test "must have some size" do
      assert {:error, %ValidationError{key: :diameter}} =
               Circle.new(position: {5, 5}, diameter: 0)
    end
  end

  describe "text" do
    test "has a position, words and a colour" do
      assert {:ok, %Text{text: "7", font_size: 12.0, background_color: nil}} =
               Text.new(position: {0, 10}, text: "7", text_color: @red)
    end

    test "must have a colour, or it would never be seen" do
      assert {:error, %ValidationError{key: :text_color}} =
               Text.new(position: {0, 10}, text: "7", text_color: nil)

      assert {:error, %ValidationError{key: :text_color}} =
               Text.new(position: {0, 10}, text: "7")
    end
  end
end
