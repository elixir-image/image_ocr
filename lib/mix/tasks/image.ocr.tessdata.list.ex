defmodule Mix.Tasks.Image.Ocr.Tessdata.List do
  @shortdoc "List installed Tesseract trained-data files"

  @moduledoc """
  Lists every `<language>.traineddata` file in the resolved trained-data
  directory along with provenance from the manifest.

  ## Usage

      mix image.ocr.tessdata.list [--path DIR]
  """

  use Mix.Task

  alias Image.OCR.{Languages, Tessdata}
  alias Image.OCR.Tessdata.Manifest

  @switches [path: :string]

  @impl Mix.Task
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: @switches)
    Mix.Task.run("app.config")
    dest = destination(opts)

    Mix.shell().info("Trained-data directory: #{dest}")

    languages =
      case Tessdata.installed_languages(datapath: dest) do
        {:ok, languages} -> languages
        {:error, exception} -> Mix.raise(Exception.message(exception))
      end

    if languages == [] do
      Mix.shell().info("(no trained-data files found)")
    else
      manifest = Manifest.read(dest)

      Enum.each(languages, fn lang -> print_language(lang, Map.get(manifest, lang)) end)
    end
  end

  defp print_language(lang, entry) do
    iso = Languages.from_tesseract(lang)
    label = if iso == lang, do: lang, else: "#{iso} (#{lang})"

    if is_nil(entry) do
      Mix.shell().info("  #{label}  (no manifest entry)")
    else
      Mix.shell().info(
        "  #{label}  variant=#{entry.variant} branch=#{entry.branch} " <>
          "size=#{entry.size}B sha256=#{String.slice(entry.sha256, 0, 12)}… " <>
          "fetched=#{entry.fetched_at}"
      )
    end
  end

  defp destination(opts) do
    case Tessdata.datapath(datapath: opts[:path]) do
      {:ok, dest} -> dest
      {:error, exception} -> Mix.raise(Exception.message(exception))
    end
  end
end
