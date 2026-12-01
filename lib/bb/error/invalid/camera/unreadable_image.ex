# SPDX-FileCopyrightText: 2026 James Harton
#
# SPDX-License-Identifier: Apache-2.0

defmodule BB.Error.Invalid.Camera.UnreadableImage do
  @moduledoc """
  An image file a camera was told to replay can't be turned into frames.

  `file` is the entry exactly as it was given, a path or `{app, path}`, so the
  message points at the line that needs fixing. `reason` is a `File` error
  such as `:enoent`, `{:unknown_application, app}` when `app` has no priv
  directory, or `:not_an_image` when the file was read but couldn't be
  decoded.
  """
  use BB.Error,
    class: :invalid,
    fields: [:file, :reason]

  @type t :: %__MODULE__{
          file: Path.t() | {atom(), Path.t()},
          reason: term()
        }

  defimpl BB.Error.Severity do
    def severity(_), do: :error
  end

  def message(error) do
    "Can't read the image #{describe_file(error.file)}: #{describe_reason(error.reason)}."
  end

  defp describe_file({app, path}), do: "#{inspect(path)} in #{inspect(app)}'s priv directory"
  defp describe_file(path), do: inspect(path)

  defp describe_reason(:not_an_image), do: "not an image format OpenCV can decode"

  defp describe_reason({:unknown_application, app}),
    do: "#{inspect(app)} isn't a loaded application, so it has no priv directory"

  defp describe_reason(reason), do: :file.format_error(reason)
end
