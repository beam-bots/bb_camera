# SPDX-FileCopyrightText: 2026 James Harton
#
# SPDX-License-Identifier: Apache-2.0

defmodule BB.Camera.SyntheticTest do
  use ExUnit.Case, async: false
  use Mimic

  alias BB.Camera
  alias BB.Camera.{Media, Synthetic}

  alias BB.Camera.TestBots.{
    FailingCamera,
    FreeRunningCamera,
    HandTickedCamera,
    ImageFileCamera,
    MixedTopology,
    PrivImageFileCamera,
    SingleCamera,
    SizedImageFileCamera
  }

  alias BB.Camera.Synthetic.ImageFiles
  alias BB.Error.Invalid.Camera.{MissingDependency, UnknownStreamInfo, UnreadableImage}
  alias BB.Message
  alias BB.Message.Camera.{BeginCapture, EndCapture, Frame}

  describe "default frames" do
    test "are whole I420 frames at the size asked for" do
      for frame <- Synthetic.default_frames(640, 480) do
        assert {:ok, %Message{payload: %Frame{}}} =
                 Frame.new(:eye, format: {:raw, :I420}, width: 640, height: 480, data: frame)
      end
    end

    test "differ from each other, so a test can tell one from the next" do
      frames = Synthetic.default_frames(160, 120)
      assert length(Enum.uniq(frames)) == length(frames)
    end
  end

  describe "externally clocked" do
    setup do
      start_supervised!(SingleCamera)
      {:ok, session} = Media.open(SingleCamera, :eye)
      on_exit(fn -> Media.close(session) end)
      %{session: session}
    end

    test "produces a frame per call and no others", %{session: session} do
      :ok = Synthetic.capture_frame(SingleCamera, :eye)

      assert {:ok, %Message{frame_id: :eye, payload: %Frame{sequence: 0}}} =
               Media.next(session, 1_000)

      :ok = Synthetic.capture_frame(SingleCamera, :eye)
      assert {:ok, %Message{payload: %Frame{sequence: 1}}} = Media.next(session, 1_000)
    end

    test "cycles its frames, so successive frames are byte-distinguishable", %{session: session} do
      frames =
        for _ <- 1..4 do
          :ok = Synthetic.capture_frame(SingleCamera, :eye)
          {:ok, frame} = Media.next(session, 1_000)
          frame.payload.data
        end

      assert frames == Synthetic.default_frames(160, 120)
    end

    test "stamps capture timestamps on every frame", %{session: session} do
      :ok = Synthetic.capture_frame(SingleCamera, :eye)
      assert {:ok, frame} = Media.next(session, 1_000)

      assert is_integer(frame.monotonic_time)
      assert is_integer(frame.wall_time)
      assert frame.wall_time > 0
    end
  end

  describe "geometry" do
    setup do
      start_supervised!(MixedTopology)
      :ok
    end

    test "is what it was asked for" do
      BB.subscribe(MixedTopology, [:sensor, :base, :neck, :head, :eye])

      {:ok, session} = Media.open(MixedTopology, :eye)
      assert_receive {:bb, _, %BB.Message{payload: %BeginCapture{stream_info: info}}}

      assert info.width == 640
      assert info.height == 480

      :ok = Synthetic.capture_frame(MixedTopology, :eye)

      assert {:ok, %Message{payload: %Frame{width: 640, height: 480}}} =
               Media.next(session, 1_000)

      Media.close(session)
    end

    test "must be even, since I420 halves its chroma in both directions" do
      assert {:error, %BB.Error.Invalid.Camera.UnsupportedFormat{reason: :invalid_dimensions}} =
               Synthetic.stream_info(width: 161, height: 120)
    end
  end

  describe "capture failure" do
    setup do
      start_supervised!(FailingCamera)
      :ok
    end

    test "a camera that can't start reports failure rather than silence" do
      BB.subscribe(FailingCamera, [:sensor, :head, :eye])
      {:ok, session} = Media.open(FailingCamera, :eye)

      assert {:error, error} = Media.next(session, 1_000)
      assert error.__struct__ == BB.Error.Hardware.Camera.CaptureFailed

      assert_receive {:bb, _, %BB.Message{payload: %EndCapture{reason: :error}}}
    end

    test "passes its retry delay to the hub, which retries while it is watched" do
      BB.subscribe(FailingCamera, [:sensor, :head, :eye])
      {:ok, _session} = Media.open(FailingCamera, :eye)
      assert_receive {:bb, _, %BB.Message{payload: %EndCapture{reason: :error}}}

      {:ok, hub} = Camera.hub(FailingCamera, :eye)
      send(hub, :retry_capture)

      assert_receive {:bb, _, %BB.Message{payload: %EndCapture{reason: :error}}}
    end

    test "never claims to be capturing" do
      {:ok, _session} = Media.open(FailingCamera, :eye)

      refute Enum.any?(Camera.discover(FailingCamera), &(&1.status == :capturing))
    end
  end

  describe "rate clocked" do
    setup do
      start_supervised!(FreeRunningCamera)
      :ok
    end

    test "produces frames without being asked to" do
      {:ok, session} = Media.open(FreeRunningCamera, :eye)

      assert {:ok, %Message{payload: %Frame{}}} = Media.next(session, 2_000)
      assert {:ok, %Message{payload: %Frame{}}} = Media.next(session, 2_000)

      Media.close(session)
    end

    test "declares the frame rate it was configured with" do
      assert {:ok, info} = Camera.stream_info(FreeRunningCamera, :eye)
      assert info.frame_rate == 200.0
    end

    test "stops producing when the last consumer goes" do
      BB.subscribe(FreeRunningCamera, [:sensor, :head, :eye])

      {:ok, session} = Media.open(FreeRunningCamera, :eye)
      assert {:ok, %Message{payload: %Frame{}}} = Media.next(session, 2_000)

      Media.close(session)
      assert_receive {:bb, _, %BB.Message{payload: %EndCapture{reason: :no_subscribers}}}
    end
  end

  describe "restarting a rate-clocked capture" do
    setup do
      start_supervised!(HandTickedCamera)
      attach_loop_telemetry(HandTickedCamera)
      BB.subscribe(HandTickedCamera, [:sensor, :head, :eye])
      %{camera: BB.Process.whereis(HandTickedCamera, :eye)}
    end

    test "starts a new run rather than measuring across the time it was stopped",
         %{camera: camera} do
      {:ok, session} = Media.open(HandTickedCamera, :eye)
      assert_receive {:bb, _, %Message{payload: %BeginCapture{}}}
      send(camera, :tick)
      send(camera, :tick)
      assert_receive {:loop_tick, %{label: :capture}}

      Media.close(session)
      assert_receive {:bb, _, %Message{payload: %EndCapture{}}}

      {:ok, session} = Media.open(HandTickedCamera, :eye)
      assert_receive {:bb, _, %Message{payload: %BeginCapture{}}}
      send(camera, :tick)

      # The tick has been handled by the time this call is answered. Measured
      # from the previous session's last tick, it would have reported an
      # interval spanning the whole stop.
      :sys.get_state(camera)
      refute_received {:loop_tick, %{label: :capture}}

      Media.close(session)
    end
  end

  describe "frames from files" do
    test "come out at the first image's size, rounded down to even, in order" do
      start_supervised!(ImageFileCamera)

      frames = capture_frames(ImageFileCamera, 5)

      assert Enum.map(frames, &{&1.width, &1.height}) == List.duplicate({6, 4}, 5)
      assert Enum.map(frames, &byte_size(&1.data)) == List.duplicate(div(6 * 4 * 3, 2), 5)

      # BT.601 luma as OpenCV converts it: white is 235, black 16, and the grey
      # image's 100 is 102. The transparent image is white with its alpha
      # dropped. Every one is neutral, so its chroma is 128 throughout.
      assert Enum.map(frames, &luma(&1, 6, 4)) == [235, 16, 102, 235, 235]
      assert Enum.all?(frames, &(chroma(&1, 6, 4) == 128))
    end

    test "are resized to an explicit width and height" do
      start_supervised!(SizedImageFileCamera)

      assert [%Frame{width: 4, height: 2} = frame] = capture_frames(SizedImageFileCamera, 1)
      assert byte_size(frame.data) == div(4 * 2 * 3, 2)
      assert luma(frame, 4, 2) == 235
    end

    test "resolve `{app, path}` in the application's priv directory" do
      priv_dir = :code.priv_dir(:bb_camera)
      File.mkdir_p!(priv_dir)
      image = Path.join(priv_dir, "white.png")
      File.cp!(Path.expand("../../fixtures/white.png", __DIR__), image)
      on_exit(fn -> File.rm!(image) end)

      start_supervised!(PrivImageFileCamera)

      assert [%Frame{width: 6, height: 4} = frame] = capture_frames(PrivImageFileCamera, 1)
      assert luma(frame, 6, 4) == 235
    end

    test "can't be declared without a width and height, since the images decide them" do
      assert {:error, %UnknownStreamInfo{reason: :size_from_image_files}} =
               Synthetic.stream_info(frames_from_files: ["dog.jpg"], width: 640)

      assert {:ok, %{width: 640, height: 480}} =
               Synthetic.stream_info(frames_from_files: ["dog.jpg"], width: 640, height: 480)
    end

    test "a missing file stops the camera starting, naming the file" do
      assert {:stop, %UnreadableImage{file: "missing.png", reason: :enoent} = error} =
               init_with(frames_from_files: ["missing.png"])

      assert Exception.message(error) =~ ~s("missing.png")
    end

    test "a file that isn't an image stops the camera starting" do
      not_an_image = __ENV__.file

      assert {:stop, %UnreadableImage{file: ^not_an_image, reason: :not_an_image}} =
               init_with(frames_from_files: [not_an_image])
    end

    test "an application with no priv directory stops the camera starting" do
      assert {:stop,
              %UnreadableImage{
                file: {:not_an_app, "dog.jpg"},
                reason: {:unknown_application, :not_an_app}
              }} = init_with(frames_from_files: [{:not_an_app, "dog.jpg"}])
    end

    test "need evision, and say so when it's missing" do
      stub(ImageFiles, :evision_available?, fn -> false end)

      assert {:stop, %MissingDependency{option: :frames_from_files, dependency: :evision} = error} =
               init_with(frames_from_files: ["dog.jpg"])

      assert Exception.message(error) =~ ":evision"
    end

    test "can't be combined with `frames`" do
      assert {:stop, %Spark.Options.ValidationError{key: :frames_from_files}} =
               init_with(frames: [], frames_from_files: ["dog.jpg"])
    end

    test "must name at least one file" do
      assert {:stop, %Spark.Options.ValidationError{key: :frames_from_files}} =
               init_with(frames_from_files: [])
    end
  end

  defp capture_frames(robot, count) do
    BB.subscribe(robot, [:sensor, :head, :eye])
    {:ok, session} = Media.open(robot, :eye)
    assert_receive {:bb, _, %Message{payload: %BeginCapture{}}}

    frames =
      for _ <- 1..count do
        :ok = Synthetic.capture_frame(robot, :eye)
        {:ok, %Message{payload: frame}} = Media.next(session, 1_000)
        frame
      end

    Media.close(session)
    frames
  end

  defp attach_loop_telemetry(robot) do
    handler_id = "synthetic-loop-#{:erlang.unique_integer([:positive])}"
    test_pid = self()

    :telemetry.attach(
      handler_id,
      [:bb, :loop, :tick],
      fn
        _event, measurements, %{robot: ^robot} = metadata, _ ->
          send(test_pid, {:loop_tick, Map.merge(measurements, metadata)})

        _event, _measurements, _metadata, _ ->
          :ok
      end,
      nil
    )

    on_exit(fn -> :telemetry.detach(handler_id) end)
  end

  # Every image here is a single flat colour, so one value describes a plane.
  defp luma(frame, width, height) do
    <<luma::binary-size(width * height), _chroma::binary>> = frame.data
    single_value(luma)
  end

  defp chroma(frame, width, height) do
    <<_luma::binary-size(width * height), chroma::binary>> = frame.data
    single_value(chroma)
  end

  defp single_value(plane) do
    [value] = plane |> :binary.bin_to_list() |> Enum.uniq()
    value
  end

  # Errors in the files are found before the camera starts its hub, so `init/1`
  # can be called directly without a robot behind it.
  defp init_with(opts) do
    Synthetic.init(
      [
        bb: %{robot: SingleCamera, path: [:eye]},
        clock: :external,
        publish_rate: :external,
        retry_delay: :external,
        fail_capture: false
      ] ++ opts
    )
  end
end
