# SPDX-FileCopyrightText: 2026 James Harton
#
# SPDX-License-Identifier: Apache-2.0

defmodule BB.Camera.EstimatorSource do
  @moduledoc """
  Delivers a camera's frames to the estimators nested inside it.

  Every camera names this as its `c:BB.Sensor.estimator_source/0`, through
  `use BB.Camera`, so an estimator declared inside a camera sensor receives
  each frame in `c:BB.Estimator.handle_input/2`, as a `%BB.Message{}` whose
  payload is a `BB.Message.Camera.Frame`:

      sensor :eye, {BB.Camera.Synthetic, width: 640, height: 480} do
        estimator :detector, MyDetector
      end

  It is a consumer like any other, over `BB.Camera.subscribe/3` and
  `BB.Camera.request/1`. The estimator asks for a frame only when it has
  finished with the last, so one that falls behind is handed the newest frame
  when it is ready rather than a backlog, and nothing it hasn't asked for
  reaches its mailbox.

  The envelope's `monotonic_time` is when the frame was captured, not when it
  was delivered, so `max_input_age` and the estimator's input-to-output
  latency are measured from capture. `lost_after` counts from the last frame
  that passed intake, and `latency_budget` from how long `handle_input/2`
  took, as for any other estimator.

  The estimator stays subscribed through the end of a capture, and through a
  failed one. The hub restarts a capture that ended cleanly while anyone is
  still subscribed, so a clean end is only a pause, and the estimator asks
  again. A failed capture is retried by the hub after a backoff, which can
  grow to tens of seconds, so it is reported as `{:failed, error}`: the
  estimator goes `:lost` with reason `:source_failed`, firing its `on_lost`,
  and asks again, recovering when frames resume. An estimator whose camera has stopped producing for any
  other reason is told so by `lost_after`, as one whose sensor has stopped
  publishing is.

  A camera whose hub has gone is a different matter - the subscription is
  dead - so the source reports it ended and the estimator goes `:lost` with
  reason `:source_ended`. It doesn't stop itself. The hub is linked to its
  driver, so the driver has gone too, and `BB.SensorEstimatorSupervisor`
  restarts the driver and then the estimator, which subscribes to the new
  driver's hub.
  """

  @behaviour BB.Estimator.Source

  alias BB.Camera
  alias BB.Camera.Subscription
  alias BB.Message
  alias BB.Message.Camera.Frame

  @impl BB.Estimator.Source
  def subscribe(robot, sensor_path, _args) do
    Camera.subscribe(robot, List.last(sensor_path))
  end

  @impl BB.Estimator.Source
  def input_event(
        %Subscription{ref: ref},
        {:bb_camera, ref, %Message{payload: %Frame{}} = frame}
      ),
      do: {:input, frame}

  # Arrives immediately ahead of the frame that answers the request, so asking
  # again here would leave a second request outstanding behind that frame.
  def input_event(%Subscription{ref: ref}, {:bb_camera, ref, {:stream_info, _info}}),
    do: :no_input

  # The hub spends the request of every consumer it tells a capture has ended,
  # cleanly or not, so the estimator has to ask again to be served by the next
  # session.
  def input_event(%Subscription{ref: ref}, {:bb_camera, ref, :end_of_capture}), do: :spent

  def input_event(%Subscription{ref: ref}, {:bb_camera, ref, {:capture_failed, error}}),
    do: {:failed, error}

  def input_event(%Subscription{monitor: monitor}, {:DOWN, monitor, :process, _hub, reason}),
    do: {:ended, reason}

  def input_event(_subscription, _message), do: nil

  # A hub that has died answers with an error, and the monitor in the
  # subscription reports the same death as `{:ended, reason}`. That is the one
  # place the estimator acts on it.
  @impl BB.Estimator.Source
  def request(subscription) do
    _ = Camera.request(subscription)
    :ok
  end
end
