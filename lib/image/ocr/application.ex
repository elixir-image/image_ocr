defmodule Image.OCR.Application do
  @moduledoc false

  # Starts `Image.OCR.Supervisor` with the configured pools. A host that
  # owns the supervision sets the dependency to `runtime: false`, so this
  # never runs, and starts the supervisor itself.

  use Application

  @impl true
  def start(_type, _args) do
    Image.OCR.Supervisor.start_link()
  end
end
