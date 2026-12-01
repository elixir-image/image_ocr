defmodule Image.OCR.Tessdata do
  @moduledoc """
  Helpers for resolving and managing Tesseract trained-data (`tessdata`) files.

  Trained-data files (`<lang>.traineddata`) live in a directory that Tesseract
  reads at initialisation time. `Image.OCR` resolves that directory in the
  following order:

  1. The `:datapath` option passed to `Image.OCR.new/1`.

  2. The `:tessdata_path` application environment value:

         config :image_ocr, tessdata_path: "/var/lib/image_ocr/tessdata"

  3. The `TESSDATA_PREFIX` operating-system environment variable.

  4. The vendored fallback at `priv/tessdata/` inside the `:image_ocr` package.

  See `Mix.Tasks.Image.Ocr.Tessdata.Add` and friends for managing the contents
  of a configured directory.

  """

  alias Image.OCR.{Error, LanguageError, Languages}

  @vendored_subdir "tessdata"
  @suffix ".traineddata"

  @doc """
  Returns the absolute path to the directory in which trained-data files are
  read from and written to.

  ### Arguments

  * `options` is an optional keyword list. See the options below.

  ### Options

  * `:datapath` is an explicit path that overrides every other lookup. When
    `nil` (the default) the standard resolution order is used.

  ### Returns

  * `{:ok, path}` where `path` is the absolute path to the trained-data
    directory, or

  * `{:error, %Image.OCR.Error{reason: :invalid_datapath}}` if `:datapath`,
    or the `:tessdata_path` application environment value, is not a
    string, or

  * `{:error, %Image.OCR.Error{reason: :invalid_options}}` if `options` is
    not a keyword list.

  ### Examples

      iex> {:ok, path} = Image.OCR.Tessdata.datapath()
      iex> File.dir?(path)
      true

      iex> {:error, error} = Image.OCR.Tessdata.datapath(datapath: 42)
      iex> error.reason
      :invalid_datapath

  """
  @spec datapath(keyword()) :: {:ok, String.t()} | {:error, Error.t()}
  def datapath(options \\ []) do
    if Keyword.keyword?(options) do
      options
      |> Keyword.get(:datapath)
      |> resolve_datapath()
    else
      {:error, Error.exception(reason: :invalid_options, value: options)}
    end
  end

  defp resolve_datapath(nil) do
    cond do
      configured = Application.get_env(:image_ocr, :tessdata_path) ->
        expand(configured)

      env = System.get_env("TESSDATA_PREFIX") ->
        expand(env)

      true ->
        {:ok, vendored_path()}
    end
  end

  defp resolve_datapath(explicit) do
    expand(explicit)
  end

  defp expand(path) when is_binary(path) and path != "" do
    {:ok, Path.expand(path)}
  end

  defp expand(path) do
    {:error, Error.exception(reason: :invalid_datapath, value: path)}
  end

  @doc """
  Returns the absolute path to the directory of trained-data shipped with the
  `image_ocr` package.

  ### Returns

  * A string containing the absolute path to the vendored trained-data
    directory.

  ### Examples

      iex> Image.OCR.Tessdata.vendored_path() |> String.ends_with?("priv/tessdata")
      true

  """
  @spec vendored_path() :: String.t()
  def vendored_path do
    :image_ocr
    |> Application.app_dir("priv")
    |> Path.join(@vendored_subdir)
  end

  @doc """
  Returns the list of language codes installed in the resolved trained-data
  directory.

  ### Arguments

  * `options` is an optional keyword list. See `datapath/1` for the supported
    options.

  ### Returns

  * `{:ok, languages}` where `languages` is a list of trained-data codes
    (for example `["eng", "fra"]`) sorted alphabetically. It is `[]` when
    the directory does not exist or cannot be read, or

  * `{:error, %Image.OCR.Error{}}` for any error `datapath/1` returns.

  ### Examples

      iex> {:ok, languages} = Image.OCR.Tessdata.installed_languages()
      iex> "eng" in languages
      true

  """
  @spec installed_languages(keyword()) :: {:ok, [String.t()]} | {:error, Error.t()}
  def installed_languages(options \\ []) do
    with {:ok, path} <- datapath(options) do
      {:ok, list_languages(path)}
    end
  end

  defp list_languages(path) do
    case File.ls(path) do
      {:ok, entries} ->
        entries
        |> Enum.filter(&String.ends_with?(&1, @suffix))
        |> Enum.map(&String.replace_suffix(&1, @suffix, ""))
        |> Enum.sort()

      {:error, _reason} ->
        []
    end
  end

  @doc """
  Returns the absolute path to the trained-data file for `language` inside the
  resolved trained-data directory.

  ### Arguments

  * `language` is a trained-data code such as `"eng"`, `"chi_sim"` or
    `"script/Latin"`.

  * `options` is an optional keyword list. See `datapath/1` for the supported
    options.

  ### Returns

  * `{:ok, path}` where `path` is the absolute path. The file is not
    guaranteed to exist, or

  * `{:error, %Image.OCR.LanguageError{reason: :invalid}}` if `language` is
    not a trained-data code (letters, digits and underscores, optionally
    under `script/`), so it cannot name a file outside the directory, or

  * `{:error, %Image.OCR.Error{}}` for any error `datapath/1` returns.

  ### Examples

      iex> {:ok, path} = Image.OCR.Tessdata.language_file("eng")
      iex> Path.basename(path)
      "eng.traineddata"

  """
  @spec language_file(String.t(), keyword()) ::
          {:ok, String.t()} | {:error, Error.t() | LanguageError.t()}
  def language_file(language, options \\ []) do
    if Languages.trained_data_name?(language) do
      with {:ok, path} <- datapath(options) do
        {:ok, Path.join(path, language <> @suffix)}
      end
    else
      {:error, LanguageError.exception(locale: language, reason: :invalid)}
    end
  end

  @doc """
  Returns whether `language` has a trained-data file in the resolved
  trained-data directory.

  ### Arguments

  * `language` is a trained-data code such as `"eng"`.

  * `options` is an optional keyword list. See `datapath/1` for the supported
    options.

  ### Returns

  * `true` if the file exists, or

  * `false` if it does not, or if `language` or `options` is invalid.

  ### Examples

      iex> Image.OCR.Tessdata.installed?("eng")
      true

      iex> Image.OCR.Tessdata.installed?("../eng")
      false

  """
  @spec installed?(String.t(), keyword()) :: boolean()
  def installed?(language, options \\ []) do
    case language_file(language, options) do
      {:ok, path} -> File.exists?(path)
      {:error, _exception} -> false
    end
  end
end
