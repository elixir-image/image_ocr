defmodule Image.OCR.InputTest do
  use ExUnit.Case, async: true

  alias Image.OCR.Input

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
        assert Input.to_vimage(charlist) == {:error, {:unsupported_input, :invalid_charlist}}
      end
    end
  end
end
