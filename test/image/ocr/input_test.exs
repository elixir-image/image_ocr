defmodule Image.OCR.InputTest do
  use ExUnit.Case, async: true

  alias Image.OCR.Input

  doctest Image.OCR.Input

  @fixture "test/support/fixtures/does_not_exist.png"

  describe "to_vimage/1 with a charlist" do
    test "treats a charlist as a path, as a string would be" do
      assert Input.to_vimage(String.to_charlist(@fixture)) == Input.to_vimage(@fixture)
    end

    test "accepts nested chardata" do
      assert Input.to_vimage([~c"test/", ["support", ~c"/x.png"]]) ==
               Input.to_vimage("test/support/x.png")
    end

    test "rejects a list that is not chardata" do
      for charlist <- [[:a], [-1], [0xD800], [0x110000], [1.5], [<<0xFF>>], [?a | ?b]] do
        assert {:error, %Image.OCR.Error{reason: :unsupported_input, value: ^charlist}} =
                 Input.to_vimage(charlist)
      end
    end
  end

  describe "to_pixel_buffer/1" do
    test "rejects something that is not an image" do
      for input <- [nil, "x", 42] do
        assert {:error, %Image.OCR.Error{reason: :unsupported_input, value: ^input}} =
                 Input.to_pixel_buffer(input)
      end
    end
  end
end
