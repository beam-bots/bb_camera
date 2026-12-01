# SPDX-FileCopyrightText: 2026 James Harton
#
# SPDX-License-Identifier: Apache-2.0

defmodule BB.Error.Invalid.Camera.MissingDependency do
  @moduledoc """
  A camera option needs an optional dependency the project doesn't have.

  `bb_camera` keeps heavy dependencies optional, so a robot that doesn't use
  the option doesn't have to build them. A robot that does has to add the
  dependency to its own `mix.exs`.
  """
  use BB.Error,
    class: :invalid,
    fields: [:option, :dependency]

  @type t :: %__MODULE__{option: atom(), dependency: atom()}

  defimpl BB.Error.Severity do
    def severity(_), do: :error
  end

  def message(error) do
    "The #{inspect(error.option)} option needs #{inspect(error.dependency)}, " <>
      "which is an optional dependency of bb_camera. " <>
      "Add #{inspect(error.dependency)} to your project's dependencies."
  end
end
