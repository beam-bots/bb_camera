<!--
SPDX-FileCopyrightText: 2026 James Harton

SPDX-License-Identifier: Apache-2.0
-->

# Change Log

All notable changes to this project will be documented in this file.
See [Conventional Commits](Https://conventionalcommits.org) for commit guidelines.

<!-- changelog -->

## [v0.4.1](https://github.com/beam-bots/bb_camera/compare/v0.4.0...v0.4.1) (2026-12-08)




### Improvements:

* add a `Polygon` annotation primitive for regions with holes (#11) by James Harton

## [v0.4.0](https://github.com/beam-bots/bb_camera/compare/v0.3.0...v0.4.0) (2026-12-02)




### Improvements:

* replay image files from `BB.Camera.Synthetic` with `frames_from_files` (#6) by James Harton

## [v0.3.0](https://github.com/beam-bots/bb_camera/compare/v0.2.0...v0.3.0) (2026-11-30)
### Breaking Changes:

* camera frames as messages, estimators on camera frames, and annotations (#4) by James Harton



### Improvements:

* retry a failed capture with backoff while subscribers remain (#3) by James Harton

## [v0.2.0](https://github.com/beam-bots/bb_camera/compare/v0.1.1...v0.2.0) (2026-11-26)
### Breaking Changes:

* carry raw frames only by James Harton



### Improvements:

* stamp frames with joint configurations at their capture time by James Harton

## [v0.1.1](https://github.com/beam-bots/bb_camera/compare/v0.1.0...v0.1.1) (2026-11-18)




### Bug Fixes:

* scope the `decimal` override to dev/test so the package can be built by James Harton

## [v0.1.0](https://github.com/beam-bots/bb_camera/compare/v0.1.0...v0.1.0) (2026-11-18)
### Breaking Changes:

* call the capture-state cadence `publish_rate`, not a telemetry clock by James Harton



### Improvements:

* record where the camera was on every frame by James Harton

* measure the real frame rate in the hub and publish it by James Harton

* configure cameras through parameters, not a settings channel by James Harton

* use `Spark.implements_behaviour?/2` to detect camera drivers by James Harton

### Bug Fixes:

* don't measure a new capture session against the last one's end by James Harton

* don't serve or strand consumers across a capture session boundary by James Harton
