defmodule ScanTest do
  use ExUnit.Case
  import Streaming

  ## Example from Stream.scan/3 documentation for comparison
  #
  # stream = Stream.scan(1..5, 0, &(&1 + &2))
  # Enum.to_list(stream)
  # => [1, 3, 6, 10, 15]
  #

  test "scan" do
    stream =
      streaming x <- 1..5, scan: 0 do
        acc -> x + acc
      end

    assert [1, 3, 6, 10, 15] == Enum.to_list(stream)
  end

  test "scan clause can reuse a generator variable name" do
    stream =
      streaming x <- [1, 2, 3], scan: 0 do
        x -> x + 1
      end

    assert [1, 2, 3] == Enum.to_list(stream)
  end

  test "scan with guard in generator" do
    stream =
      streaming {type, n} when type != :guest <- [user: 1, guest: 2, admin: 3], scan: 0 do
        acc -> acc + n
      end

    assert [1, 4] == Enum.to_list(stream)
  end

  test "scan with bitstring generator" do
    stream =
      streaming <<x::binary-size(2) <- "string">>, scan: [] do
        acc -> [x | acc]
      end

    expected = [["st"], ["ri", "st"], ["ng", "ri", "st"]]
    assert expected == Enum.to_list(stream)
  end

  test "scan with ignored fields in bitstring generator" do
    stream =
      streaming <<_::8, x::8 <- "abcd">>, scan: 0 do
        acc -> acc + x
      end

    assert [?b, ?b + ?d] == Enum.to_list(stream)
  end
end
