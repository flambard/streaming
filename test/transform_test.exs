defmodule TransformTest do
  use ExUnit.Case
  import Streaming

  ## Example from Stream.transform/3 documentation for comparison
  #
  # enum = 1001..9999
  # n = 3
  #
  # stream =
  #   Stream.transform(enum, 0, fn i, acc ->
  #     if acc < n, do: {[i], acc + 1}, else: {:halt, acc}
  #   end)
  #
  # Enum.to_list(stream)
  # [1001, 1002, 1003]
  #

  test "transform" do
    enum = 1001..9999
    n = 3

    stream =
      streaming i <- enum, transform: 0 do
        acc -> if acc < n, do: {[i], acc + 1}, else: {:halt, acc}
      end

    assert [1001, 1002, 1003] == Enum.to_list(stream)
  end

  test "transform with multiple generators" do
    stream =
      streaming x <- 1..3, y <- 4..6, transform: 0 do
        acc -> if acc < 2, do: {[x, y], acc + 1}, else: {:halt, acc}
      end

    expected = [1, 4, 1, 5, 2, 4, 2, 5, 3, 4, 3, 5]
    assert expected == Enum.to_list(stream)
  end

  test "transform with filter" do
    enum = 1001..9999
    n = 3

    stream =
      streaming i <- enum, rem(i, 2) == 0, transform: 0 do
        acc -> if acc < n, do: {[i], acc + 1}, else: {:halt, acc}
      end

    assert [1002, 1004, 1006] == Enum.to_list(stream)
  end

  test "transform with multiple clauses" do
    enum = 1001..9999
    n = 3

    stream =
      streaming i <- enum, transform: 0 do
        acc when acc < n -> {[i], acc + 1}
        acc -> {:halt, acc}
      end

    assert [1001, 1002, 1003] == Enum.to_list(stream)
  end

  test "transform with guards in both generator and clause" do
    stream =
      streaming {type, n} when type != :guest <- [user: 1, guest: 2, admin: 3, user: 4],
                transform: 0 do
        acc when acc < 4 -> {[n], acc + n}
        acc -> {:halt, acc}
      end

    assert [1, 3] == Enum.to_list(stream)
  end

  test "transform with after-clause" do
    tuple_stream =
      streaming i <- 1..100, transform: StringIO.open("string") |> elem(1) do
        pid ->
          case IO.getn(pid, "", 1) do
            :eof -> {:halt, pid}
            char -> {[{i, char}], pid}
          end
      after
        pid -> StringIO.close(pid)
      end

    expected = [{1, "s"}, {2, "t"}, {3, "r"}, {4, "i"}, {5, "n"}, {6, "g"}]
    assert expected == Enum.to_list(tuple_stream)
  end

  test "transform without after-clause evaluates init each time the stream runs" do
    stream =
      streaming i <- 1..10, transform: StringIO.open("ab") |> elem(1) do
        pid ->
          case IO.getn(pid, "", 1) do
            :eof -> {:halt, pid}
            char -> {[{i, char}], pid}
          end
      end

    assert [{1, "a"}, {2, "b"}] == Enum.to_list(stream)
    assert [{1, "a"}, {2, "b"}] == Enum.to_list(stream)
  end

  test "transform calls the after-clause when the stream is done" do
    stream =
      streaming i <- 1..3, transform: 0 do
        acc -> {[i], acc + i}
      after
        acc -> send(self(), {:after, acc})
      end

    assert [1, 2, 3] == Enum.to_list(stream)
    assert_received {:after, 6}
  end

  test "transform with else-clause emits more elements when the input is done" do
    stream =
      streaming x <- 1..5, transform: nil do
        nil -> {[], x}
        previous -> {[{previous, x}], nil}
      else
        nil -> {[], nil}
        leftover -> {[{leftover}], nil}
      end

    assert [{1, 2}, {3, 4}, {5}] == Enum.to_list(stream)
  end

  test "transform with else-clause gives a default when filters reject everything" do
    first_even_or_none = fn enum ->
      streaming x <- enum, rem(x, 2) == 0, transform: :none_yet do
        _acc -> {[x], :some}
      else
        :none_yet -> {[:none], :none_yet}
        :some -> {[], :some}
      end
    end

    assert [2, 4] == Enum.to_list(first_even_or_none.([1, 2, 3, 4]))
    assert [:none] == Enum.to_list(first_even_or_none.([1, 3]))
  end

  test "transform with else-clause and after-clause" do
    stream =
      streaming i <- 1..3, transform: 0 do
        acc -> {[i], acc + i}
      else
        acc -> {[{:sum, acc}], :done}
      after
        acc -> send(self(), {:after, acc})
      end

    assert [1, 2, 3, {:sum, 6}] == Enum.to_list(stream)
    assert_received {:after, :done}
  end

  test "transform rejects blocks other than do, else and after" do
    code = """
    import Streaming

    streaming x <- [1, 2], transform: 0 do
      acc -> {[x], acc}
    rescue
      _ -> :never
    end
    """

    assert_raise ArgumentError, ~r/options \[:transform\] and blocks \[:do, :rescue\]/, fn ->
      Code.eval_string(code)
    end
  end

  test "transform with bitstring generator" do
    tuple_stream =
      streaming <<i::8 <- "string">>, transform: StringIO.open("string") |> elem(1) do
        pid ->
          case IO.getn(pid, "", 1) do
            :eof -> {:halt, pid}
            char -> {[{char, i}], pid}
          end
      after
        pid -> StringIO.close(pid)
      end

    expected = [{"s", 115}, {"t", 116}, {"r", 114}, {"i", 105}, {"n", 110}, {"g", 103}]
    assert expected == Enum.to_list(tuple_stream)
  end
end
