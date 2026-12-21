defmodule StreamingTest do
  use ExUnit.Case

  import Streaming

  test "single infinite generator" do
    doubles_stream =
      streaming x <- 1..100 do
        x * 2
      end

    assert [2, 4, 6, 8] == Enum.take(doubles_stream, 4)
  end

  test "multiple generators" do
    all_combinations_stream =
      streaming x <- [1, 2], y <- [3, 4], z <- [5, 6] do
        {x, y, z}
      end

    all_combinations_list =
      for x <- [1, 2], y <- [3, 4], z <- [5, 6] do
        {x, y, z}
      end

    assert all_combinations_list == Enum.to_list(all_combinations_stream)
  end

  test "mismatches are filtered out" do
    users = [user: "john", admin: "meg", guest: "barbara"]

    stream =
      streaming {type, name} when type != :guest <- users do
        String.upcase(name)
      end

    assert ["JOHN", "MEG"] == Enum.to_list(stream)
  end

  test "generator and filter" do
    even_integers =
      streaming x <- [:a, :b, :c], y <- 1..100, rem(y, 2) == 0 do
        {x, y}
      end

    assert [a: 2, a: 4, a: 6] == Enum.take(even_integers, 3)
  end

  test "multiple filters" do
    even_integers =
      streaming x <- 1..100,
                rem(x, 2) == 0,
                y <- [:a, :b, :c],
                x != y do
        {x, y}
      end

    assert [{2, :a}, {2, :b}, {2, :c}] == Enum.take(even_integers, 3)
  end

  test "more than four generators, filters and options" do
    stream =
      streaming x <- 1..4, rem(x, 2) == 0, y <- 1..4, rem(y, 2) == 0, uniq: true do
        {x, y}
      end

    assert [{2, 2}, {2, 4}, {4, 2}, {4, 4}] == Enum.to_list(stream)
  end

  test "uniq" do
    character_stream =
      streaming x <- ~c"ABBA", uniq: true do
        x
      end

    assert ~c"AB" = Enum.to_list(character_stream)
  end

  test "unknown options raise a clear error" do
    code = """
    import Streaming

    streaming x <- 1..3, scna: 0 do
      acc -> acc + x
    end
    """

    assert_raise ArgumentError, ~r/options \[:scna\] and blocks \[:do\]/, fn ->
      Code.eval_string(code)
    end
  end

  test "a first argument that is not a generator raises a clear error" do
    code = """
    import Streaming

    streaming x = [1, 2] do
      x
    end
    """

    assert_raise ArgumentError, ~r/must start with a generator, got: x = \[1, 2\]/, fn ->
      Code.eval_string(code)
    end
  end

  test "uniq only accepts a literal boolean" do
    code = """
    import Streaming

    dedupe = true

    streaming x <- ~c"ABBA", uniq: dedupe do
      x
    end
    """

    assert_raise ArgumentError, ~r/:uniq option only accepts true or false, got: dedupe/, fn ->
      Code.eval_string(code)
    end
  end

  test "generator variables used only in later generators or filters do not warn" do
    code = """
    import Streaming

    streaming n <- 1..3, line <- [n, 10 - n], c <- 1..3, line < c do
      {line, c}
    end
    |> Enum.to_list()
    """

    warnings = ExUnit.CaptureIO.capture_io(:stderr, fn -> Code.eval_string(code) end)
    assert warnings == ""
  end
end
