defmodule Image.OCR.Input do
  @moduledoc """
  Normalises supported OCR inputs into a `Vix.Vips.Image.t()` and an associated
  raw pixel buffer suitable for handing to the Tesseract NIF.

  Supported inputs:

  * `%Vix.Vips.Image{}` — used directly.

  * A binary that is an existing file path — loaded with
    `Vix.Vips.Image.new_from_file/1`.

  * A binary containing encoded image data (PNG, JPEG, TIFF, …) — loaded
    with `Vix.Vips.Image.new_from_buffer/1`.

  """

  alias Image.OCR.Error
  alias Vix.Vips.Image, as: VImage
  alias Vix.Vips.Operation

  @typedoc """
  An accepted OCR input. See the moduledoc for resolution rules.
  """
  @type t :: VImage.t() | Path.t() | binary()

  @doc """
  Loads `input` as a `Vix.Vips.Image.t()`.

  ### Arguments

  * `input` is one of the values described in the moduledoc.

  ### Returns

  * `{:ok, image}` on success.

  * `{:error, %Image.OCR.Error{}}` with reason `:unsupported_input` if the
    input is not an image, a path or an encoded image binary, or
    `:image_load_failed` if libvips cannot load it.

  ### Examples

      iex> {:ok, image} = Vix.Vips.Operation.black(8, 8)
      iex> Image.OCR.Input.to_vimage(image) == {:ok, image}
      true

      iex> {:error, error} = Image.OCR.Input.to_vimage(42)
      iex> error.reason
      :unsupported_input

  """
  @spec to_vimage(t()) :: {:ok, VImage.t()} | {:error, Error.t()}
  def to_vimage(%VImage{} = image), do: {:ok, image}

  def to_vimage(binary) when is_binary(binary) do
    cond do
      looks_like_path?(binary) and File.exists?(binary) ->
        binary
        |> VImage.new_from_file()
        |> wrap_vips_error(:image_load_failed)

      byte_size(binary) >= 4 ->
        binary
        |> VImage.new_from_buffer()
        |> wrap_vips_error(:image_load_failed)

      true ->
        unsupported_input(binary)
    end
  end

  def to_vimage(charlist) when is_list(charlist) do
    if chardata?(charlist) do
      to_vimage(List.to_string(charlist))
    else
      unsupported_input(charlist)
    end
  end

  def to_vimage(other) do
    unsupported_input(other)
  end

  defp unsupported_input(input) do
    {:error, Error.exception(reason: :unsupported_input, value: input)}
  end

  defp wrap_vips_error({:ok, _image} = result, _reason) do
    result
  end

  defp wrap_vips_error({:error, detail}, reason) do
    {:error, Error.exception(reason: reason, value: vips_detail(detail))}
  end

  defp vips_detail(detail) when is_binary(detail) do
    String.trim(detail)
  end

  defp vips_detail(detail) do
    inspect(detail)
  end

  # A path given as a charlist: code points (not surrogates), UTF-8
  # binaries, or nested lists of them, as `List.to_string/1` accepts.
  defp chardata?([]) do
    true
  end

  defp chardata?([head | tail]) do
    chardata_element?(head) and chardata?(tail)
  end

  defp chardata?(_improper_tail) do
    false
  end

  defp chardata_element?(code_point)
       when is_integer(code_point) and
              (code_point in 0..0xD7FF or code_point in 0xE000..0x10FFFF) do
    true
  end

  defp chardata_element?(binary) when is_binary(binary) do
    String.valid?(binary)
  end

  defp chardata_element?(list) when is_list(list) do
    chardata?(list)
  end

  defp chardata_element?(_other) do
    false
  end

  @doc """
  Returns a tightly-packed 8-bit pixel buffer for `image`, ready to feed to
  the Tesseract NIF.

  The image is normalised in two ways:

  * Down-cast to 8 bits per band when needed.

  * Constrained to 1 band (grayscale) or 3 bands (RGB). 4-band RGBA images
    are flattened against an opaque white background; 2-band images are
    reduced to grayscale.

  ### Arguments

  * `image` is a `Vix.Vips.Image.t()`.

  ### Returns

  * `{:ok, %{pixels: binary, width: pos_integer, height: pos_integer,
    bytes_per_pixel: 1 | 3, bytes_per_line: pos_integer}}` on success.

  * `{:error, %Image.OCR.Error{}}` with reason `:unsupported_input` if
    `image` is not a `Vix.Vips.Image.t()`, `:image_processing_failed` if
    libvips cannot convert it, or `:unsupported_band_count`.

  ### Examples

      iex> {:ok, image} = Vix.Vips.Operation.black(4, 2, bands: 4)
      iex> {:ok, buffer} = Image.OCR.Input.to_pixel_buffer(image)
      iex> {buffer.width, buffer.height, buffer.bytes_per_pixel, byte_size(buffer.pixels)}
      {4, 2, 3, 24}

  """
  @spec to_pixel_buffer(VImage.t()) :: {:ok, map()} | {:error, Error.t()}
  def to_pixel_buffer(%VImage{} = image) do
    with {:ok, normalised} <- normalise(image),
         {:ok, binary} <- write_to_binary(normalised) do
      width = VImage.width(normalised)
      height = VImage.height(normalised)
      bands = VImage.bands(normalised)

      {:ok,
       %{
         pixels: binary,
         width: width,
         height: height,
         bytes_per_pixel: bands,
         bytes_per_line: width * bands
       }}
    end
  end

  def to_pixel_buffer(other) do
    unsupported_input(other)
  end

  defp write_to_binary(image) do
    image
    |> VImage.write_to_binary()
    |> wrap_vips_error(:image_processing_failed)
  end

  defp normalise(image) do
    image
    |> ensure_8bit()
    |> ensure_supported_bands()
  end

  defp ensure_8bit(image) do
    case VImage.format(image) do
      :VIPS_FORMAT_UCHAR ->
        {:ok, image}

      _other ->
        image
        |> Operation.cast(:VIPS_FORMAT_UCHAR)
        |> wrap_vips_error(:image_processing_failed)
    end
  end

  defp ensure_supported_bands({:ok, image}) do
    case VImage.bands(image) do
      1 ->
        {:ok, image}

      3 ->
        {:ok, image}

      4 ->
        image
        |> Operation.flatten(background: [255.0, 255.0, 255.0])
        |> wrap_vips_error(:image_processing_failed)

      2 ->
        image
        |> Operation.extract_band(0, n: 1)
        |> wrap_vips_error(:image_processing_failed)

      bands when bands > 4 ->
        image
        |> Operation.extract_band(0, n: 3)
        |> wrap_vips_error(:image_processing_failed)

      bands ->
        {:error, Error.exception(reason: :unsupported_band_count, value: bands)}
    end
  end

  defp ensure_supported_bands({:error, _} = error), do: error

  defp looks_like_path?(binary) do
    byte_size(binary) < 4096 and not String.contains?(binary, <<0>>) and
      String.printable?(binary)
  end
end
