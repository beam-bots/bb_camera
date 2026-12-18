# SPDX-FileCopyrightText: 2026 James Harton
#
# SPDX-License-Identifier: Apache-2.0

defmodule BB.Camera.TestBots.NotACamera do
  @moduledoc "An ordinary sensor, to prove discovery discriminates."
  use BB.Sensor

  @impl BB.Sensor
  def init(opts), do: {:ok, %{bb: opts[:bb]}}
end

defmodule BB.Camera.TestBots.SingleCamera do
  @moduledoc "One link-attached camera, driven frame by frame."
  use BB

  settings do
    name(:bb_camera_single)
  end

  topology do
    link :head do
      sensor(:eye, {BB.Camera.Synthetic, clock: :external})
    end
  end
end

defmodule BB.Camera.TestBots.FailingCamera do
  @moduledoc "A camera whose capture never starts."
  use BB

  settings do
    name(:bb_camera_failing)
  end

  topology do
    link :head do
      sensor(
        :eye,
        {BB.Camera.Synthetic, clock: :external, fail_capture: true, retry_delay: :external}
      )
    end
  end
end

defmodule BB.Camera.TestBots.FreeRunningCamera do
  @moduledoc "A camera that clocks itself, for the Membrane pipeline test."
  use BB

  settings do
    name(:bb_camera_free_running)
  end

  topology do
    link :head do
      sensor(:eye, {BB.Camera.Synthetic, clock: {:rate, 200}})
    end
  end
end

defmodule BB.Camera.TestBots.HandTickedCamera do
  @moduledoc """
  A rate-clocked camera too slow to tick on its own during a test, so a test
  can send it each `:tick` itself.
  """
  use BB

  settings do
    name(:bb_camera_hand_ticked)
  end

  topology do
    link :head do
      sensor(:eye, {BB.Camera.Synthetic, clock: {:rate, 0.001}})
    end
  end
end

defmodule BB.Camera.TestBots.GimbalCamera do
  @moduledoc """
  A camera on a joint that moves.

  The point of the pose snapshot is that a gimballed camera is somewhere
  different in every frame, so testing it needs a joint whose configuration
  can actually change.
  """
  use BB

  settings do
    name(:bb_camera_gimbal)
  end

  topology do
    link :base do
      joint :pan do
        type(:revolute)

        limit(
          lower: ~u(-90 degree),
          upper: ~u(90 degree),
          velocity: ~u(60 degree_per_second),
          effort: ~u(1 newton_meter)
        )

        link :head do
          sensor(:eye, {BB.Camera.Synthetic, clock: :external})
        end
      end
    end
  end
end

defmodule BB.Camera.TestBots.GimbalCameraWithoutHistory do
  @moduledoc """
  `GimbalCamera` on a robot that keeps no joint history, so the hub has
  nothing to look a frame's capture time up in.
  """
  use BB

  settings do
    name(:bb_camera_gimbal_without_history)
    joint_history(false)
  end

  topology do
    link :base do
      joint :pan do
        type(:revolute)

        limit(
          lower: ~u(-90 degree),
          upper: ~u(90 degree),
          velocity: ~u(60 degree_per_second),
          effort: ~u(1 newton_meter)
        )

        link :head do
          sensor(:eye, {BB.Camera.Synthetic, clock: :external})
        end
      end
    end
  end
end

defmodule BB.Camera.TestBots.MixedTopology do
  @moduledoc """
  Cameras at every attachment point, plus a sensor that isn't one.

  Discovery has to find all three cameras and none of the thermometer.
  """
  use BB

  settings do
    name(:bb_camera_mixed)
  end

  sensors do
    sensor(:overhead, {BB.Camera.Synthetic, clock: :external})
  end

  topology do
    link :base do
      sensor(:thermometer, BB.Camera.TestBots.NotACamera)

      joint :neck do
        type(:fixed)

        sensor(:neck_cam, {BB.Camera.Synthetic, clock: :external})

        link :head do
          sensor(:eye, {BB.Camera.Synthetic, clock: :external, width: 640, height: 480})
        end
      end
    end
  end
end

defmodule BB.Camera.TestBots.GatedCamera do
  @moduledoc "A camera whose every answer to the hub is a test's decision."
  use BB

  settings do
    name(:bb_camera_gated)
  end

  topology do
    link :head do
      sensor(:eye, BB.Camera.TestDriver)
    end
  end
end

defmodule BB.Camera.TestBots.ImageFileCamera do
  @moduledoc "A camera replaying image files, at the size of the first."
  use BB

  @fixtures Path.expand("../fixtures", __DIR__)

  settings do
    name(:bb_camera_image_files)
  end

  topology do
    link :head do
      sensor(
        :eye,
        {BB.Camera.Synthetic,
         clock: :external,
         frames_from_files:
           Enum.map(
             ~w(white.png black.png grey.png transparent_white.png),
             &Path.join(@fixtures, &1)
           )}
      )
    end
  end
end

defmodule BB.Camera.TestBots.SizedImageFileCamera do
  @moduledoc "A camera replaying an image file at a size it was given."
  use BB

  settings do
    name(:bb_camera_sized_image_files)
  end

  topology do
    link :head do
      sensor(
        :eye,
        {BB.Camera.Synthetic,
         clock: :external,
         width: 4,
         height: 2,
         frames_from_files: [Path.expand("../fixtures/white.png", __DIR__)]}
      )
    end
  end
end

defmodule BB.Camera.TestBots.PrivImageFileCamera do
  @moduledoc "A camera replaying an image file from an application's priv directory."
  use BB

  settings do
    name(:bb_camera_priv_image_files)
  end

  topology do
    link :head do
      sensor(
        :eye,
        {BB.Camera.Synthetic, clock: :external, frames_from_files: [{:bb_camera, "white.png"}]}
      )
    end
  end
end
