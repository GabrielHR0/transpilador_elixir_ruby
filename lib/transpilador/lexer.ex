defmodule Transpilador.Lexer do
  @moduledoc "Analisador léxico: transforma o código-fonte em uma lista de tokens."

  alias Transpilador.Token

  @spec tokenize(binary()) :: [Token.t()]

  @operators %{
    ?+ => :plus,
    ?- => :minus,
    ?* => :star,
    ?/ => :slash,
    ?( => :left_paren,
    ?) => :right_paren,
    ?, => :comma,
    ?. => :dot,
    ?@ => :at,
    ?[ => :left_bracket,
    ?] => :right_bracket,
    ?{ => :left_brace,
    ?} => :right_brace,
    ?; => :semicolon,
    ?% => :percent
  }

  # Palavras reservadas da linguagem (doc Syntax reference)
  @keywords %{
    "true" => true,
    "false" => false,
    "nil" => nil,
    "when" => :when,
    "and" => :and,
    "or" => :or,
    "not" => :not,
    "in" => :in,
    "fn" => :fn,
    "do" => :do,
    "end" => :end,
    "catch" => :catch,
    "rescue" => :rescue,
    "after" => :after,
    "else" => :else
  }

  def tokenize(source) when is_binary(source) do
    scan(source, 1, 1, [])
  end

  # Fim do codigo
  defp scan("", line, col, acc) do
    Enum.reverse([Token.new(:eof, "", nil, line, col) | acc])
  end

  # Espaços
  defp scan(<<c::utf8, rest::binary>>, line, col, acc) when c in [?\s, ?\t] do
    scan(rest, line, col + 1, acc)
  end

  # Fim de linha
  defp scan(<<?\r, ?\n, rest::binary>>, line, _col, acc) do
    scan(rest, line + 1, 1, acc)
  end

  # Fim de linha
  defp scan(<<?\n, rest::binary>>, line, _col, acc) do
    scan(rest, line + 1, 1, acc)
  end

  # Comentario: "#" ignora tudo ate o fim da linha
  defp scan(<<?#, rest::binary>>, line, col, acc) do
    {comentario, leftover} = take_while(rest, &(&1 != ?\n), [])
    scan(leftover, line, col + String.length(comentario) + 1, acc)
  end

  # Operadores que podem ter 1 ou mais caracteres
  defp scan(<<?=, rest::binary>>, line, col, acc) do
    {type, lexeme, leftover, size} =
      case rest do
        <<?=, ?=, r::binary>> -> {:equal_equal_equal, "===", r, 3}
        <<?=, r::binary>> -> {:equal_equal, "==", r, 2}
        <<?>, r::binary>> -> {:arrow, "=>", r, 2}
        <<?~, r::binary>> -> {:match_op, "=~", r, 2}
        _ -> {:equal, "=", rest, 1}
      end

    scan(leftover, line, col + size, [Token.new(type, lexeme, nil, line, col) | acc])
  end

  # Operadores que comecam com <
  defp scan(<<?<, rest::binary>>, line, col, acc) do
    {type, lexeme, leftover, size} =
      case rest do
        <<?<, ?<, r::binary>> -> {:bitwise_shift_left, "<<<", r, 3}
        <<?=, r::binary>> -> {:less_equal, "<=", r, 2}
        <<?<, r::binary>> -> {:shift_left, "<<", r, 2}
        <<?>, r::binary>> -> {:binary_concat, "<>", r, 2}
        <<?~, r::binary>> -> {:arrow_tilde, "<~", r, 2}
        <<?-, r::binary>> -> {:left_arrow, "<-", r, 2}
        _ -> {:less, "<", rest, 1}
      end

    scan(leftover, line, col + size, [Token.new(type, lexeme, nil, line, col) | acc])
  end

  # Operadores que comecam com >
  defp scan(<<?>, rest::binary>>, line, col, acc) do
    {type, lexeme, leftover, size} =
      case rest do
        <<?>, ?>, r::binary>> -> {:bitwise_shift_right, ">>>", r, 3}
        <<?=, r::binary>> -> {:greater_equal, ">=", r, 2}
        <<?>, r::binary>> -> {:shift_right, ">>", r, 2}
        _ -> {:greater, ">", rest, 1}
      end

    scan(leftover, line, col + size, [Token.new(type, lexeme, nil, line, col) | acc])
  end

  # Operadores que comecam com !
  defp scan(<<?!, rest::binary>>, line, col, acc) do
    {type, lexeme, leftover, size} =
      case rest do
        <<?=, ?=, r::binary>> -> {:not_equal_equal, "!==", r, 3}
        <<?=, r::binary>> -> {:not_equal, "!=", r, 2}
        _ -> {:bang, "!", rest, 1}
      end

    scan(leftover, line, col + size, [Token.new(type, lexeme, nil, line, col) | acc])
  end

  # Operadores que comecam com &
  defp scan(<<?&, rest::binary>>, line, col, acc) do
    {type, lexeme, leftover, size} =
      case rest do
        <<?&, ?&, r::binary>> -> {:bitwise_and, "&&&", r, 3}
        <<?&, r::binary>> -> {:and_and, "&&", r, 2}
        _ -> {:amp, "&", rest, 1}
      end

    scan(leftover, line, col + size, [Token.new(type, lexeme, nil, line, col) | acc])
  end

  # Operadores que comecam com |
  defp scan(<<?|, rest::binary>>, line, col, acc) do
    {type, lexeme, leftover, size} =
      case rest do
        <<?|, ?|, r::binary>> -> {:bitwise_or, "|||", r, 3}
        <<?|, r::binary>> -> {:or_or, "||", r, 2}
        <<?>, r::binary>> -> {:pipe, "|>", r, 2}
        _ -> {:bar, "|", rest, 1}
      end

    scan(leftover, line, col + size, [Token.new(type, lexeme, nil, line, col) | acc])
  end

  # Operadores que comecam com ~
  defp scan(<<?~, rest::binary>>, line, col, acc) do
    {type, lexeme, leftover, size} =
      case rest do
        <<?~, ?~, r::binary>> -> {:bitwise_not, "~~~", r, 3}
        <<?>, r::binary>> -> {:tilde_arrow, "~>", r, 2}
        _ -> {:tilde, "~", rest, 1}
      end

    scan(leftover, line, col + size, [Token.new(type, lexeme, nil, line, col) | acc])
  end

  # Operadores que comecam com ^
  defp scan(<<?^, rest::binary>>, line, col, acc) do
    {type, lexeme, leftover, size} =
      case rest do
        <<?^, ?^, r::binary>> -> {:bitwise_xor, "^^^", r, 3}
        _ -> {:pin, "^", rest, 1}
      end

    scan(leftover, line, col + size, [Token.new(type, lexeme, nil, line, col) | acc])
  end

  # Operadores que comecam com +
  defp scan(<<?+, rest::binary>>, line, col, acc) do
    {type, lexeme, leftover, size} =
      case rest do
        <<?+, r::binary>> -> {:list_concat, "++", r, 2}
        _ -> {:plus, "+", rest, 1}
      end

    scan(leftover, line, col + size, [Token.new(type, lexeme, nil, line, col) | acc])
  end

  # Operadores que comecam com -
  defp scan(<<?-, rest::binary>>, line, col, acc) do
    {type, lexeme, leftover, size} =
      case rest do
        <<?-, r::binary>> -> {:list_subtract, "--", r, 2}
        <<?>, r::binary>> -> {:stab, "->", r, 2}
        _ -> {:minus, "-", rest, 1}
      end

    scan(leftover, line, col + size, [Token.new(type, lexeme, nil, line, col) | acc])
  end

  # Operadores que comecam com *
  defp scan(<<?*, rest::binary>>, line, col, acc) do
    {type, lexeme, leftover, size} =
      case rest do
        <<?*, r::binary>> -> {:power, "**", r, 2}
        _ -> {:star, "*", rest, 1}
      end

    scan(leftover, line, col + size, [Token.new(type, lexeme, nil, line, col) | acc])
  end

  # Operadores que comecam com .
  defp scan(<<?., rest::binary>>, line, col, acc) do
    {type, lexeme, leftover, size} =
      case rest do
        <<?., r::binary>> -> {:range, "..", r, 2}
        _ -> {:dot, ".", rest, 1}
      end

    scan(leftover, line, col + size, [Token.new(type, lexeme, nil, line, col) | acc])
  end

  # Atomo: ":" seguido de identificador (ex.: :foo, :ok?, :_bar)
  defp scan(<<?:, c::utf8, _::binary>> = source, line, col, acc)
       when c in ?a..?z or c in ?A..?Z or c == ?_ do
    <<?:, rest::binary>> = source
    {name, leftover} = take_while(rest, &ident_char?/1, [])
    {name, leftover} = take_atom_suffix(name, leftover)
    lexeme = ":" <> name
    token = Token.new(:atom, lexeme, name, line, col)
    scan(leftover, line, col + String.length(lexeme), [token | acc])
  end

  # Operadores que comecam com :
  defp scan(<<?:, rest::binary>>, line, col, acc) do
    {type, lexeme, leftover, size} =
      case rest do
        <<?:, r::binary>> -> {:type_op, "::", r, 2}
        _ -> {:colon, ":", rest, 1}
      end

    scan(leftover, line, col + size, [Token.new(type, lexeme, nil, line, col) | acc])
  end

  # Operador de argumento padrao \\
  defp scan(<<?\\, ?\\, rest::binary>>, line, col, acc) do
    scan(rest, line, col + 2, [Token.new(:default, "\\\\", nil, line, col) | acc])
  end

  # operadores de 1 caractere
  defp scan(<<c::utf8, rest::binary>>, line, col, acc) when is_map_key(@operators, c) do
    token = Token.new(Map.fetch!(@operators, c), <<c::utf8>>, nil, line, col)
    scan(rest, line, col + 1, [token | acc])
  end

  # Identificação de numero inteiro
  defp scan(<<c::utf8, _::binary>> = source, line, col, acc) when c in ?0..?9 do
    {int_part, rest} = take_while(source, &(&1 in ?0..?9), [])

    case rest do
      <<?., d::utf8, _::binary>> when d in ?0..?9 ->
        <<?., after_dot::binary>> = rest
        {frac, rest2} = take_while(after_dot, &(&1 in ?0..?9), [])
        {exp, rest3} = take_exponent(rest2)
        lexeme = int_part <> "." <> frac <> exp
        token = Token.new(:float, lexeme, String.to_float(lexeme), line, col)
        scan(rest3, line, col + String.length(lexeme), [token | acc])

      _ ->
        token = Token.new(:integer, int_part, String.to_integer(int_part), line, col)
        scan(rest, line, col + String.length(int_part), [token | acc])
    end
  end

  # Char literal: ?a ou ?<escape>
  defp scan(<<??, ?\\, c, rest::binary>>, line, col, acc) do
    token = Token.new(:char, <<??, ?\\, c>>, escape_char(c), line, col)
    scan(rest, line, col + 3, [token | acc])
  end

  defp scan(<<??, c::utf8, rest::binary>>, line, col, acc) do
    token = Token.new(:char, <<??>> <> <<c::utf8>>, c, line, col)
    scan(rest, line, col + 2, [token | acc])
  end

  # String: "..." com escapes e multiplas linhas
  defp scan(<<?", rest::binary>>, line, col, acc) do
    {content, leftover, new_line, new_col} = take_string(rest, [], line, col + 1)
    token = Token.new(:string, "\"" <> content <> "\"", Macro.unescape_string(content), line, col)
    scan(leftover, new_line, new_col + 1, [token | acc])
  end

  # Identificador: comeca com letra ou _
  defp scan(<<c::utf8, _::binary>> = source, line, col, acc)
       when c in ?a..?z or c in ?A..?Z or c == ?_ do
    {lexeme, leftover} = take_while(source, &ident_char?/1, [])
    type = Map.get(@keywords, lexeme, :identifier)
    token = Token.new(type, lexeme, nil, line, col)
    scan(leftover, line, col + String.length(lexeme), [token | acc])
  end

  defp ident_char?(c), do: c in ?a..?z or c in ?A..?Z or c in ?0..?9 or c == ?_

  defp take_atom_suffix(name, <<c, rest::binary>>) when c in [??, ?!] do
    {name <> <<c>>, rest}
  end

  defp take_atom_suffix(name, leftover), do: {name, leftover}

  defp take_exponent(<<e, rest::binary>>) when e in [?e, ?E] do
    {digits, leftover} = take_signed_digits(rest)

    if digits == "" do
      {"", <<e, rest::binary>>}
    else
      {<<e>> <> digits, leftover}
    end
  end

  defp take_exponent(rest), do: {"", rest}

  defp take_signed_digits(<<s, rest::binary>>) when s in [?+, ?-] do
    {digits, leftover} = take_while(rest, &(&1 in ?0..?9), [])

    if digits == "" do
      {"", <<s, rest::binary>>}
    else
      {<<s>> <> digits, leftover}
    end
  end

  defp take_signed_digits(rest), do: take_while(rest, &(&1 in ?0..?9), [])

  defp escape_char(?n), do: 10
  defp escape_char(?t), do: 9
  defp escape_char(?r), do: 13
  defp escape_char(?s), do: 32
  defp escape_char(?0), do: 0
  defp escape_char(?\\), do: 92
  defp escape_char(?"), do: 34
  defp escape_char(c), do: c

  defp take_string(<<?", rest::binary>>, acc, line, col) do
    {acc |> Enum.reverse() |> IO.iodata_to_binary(), rest, line, col}
  end

  defp take_string(<<?\\, c, rest::binary>>, acc, line, col) do
    take_string(rest, [<<?\\, c>> | acc], line, col + 2)
  end

  defp take_string(<<?\n, rest::binary>>, acc, line, _col) do
    take_string(rest, ["\n" | acc], line + 1, 1)
  end

  defp take_string(<<c::utf8, rest::binary>>, acc, line, col) do
    take_string(rest, [<<c::utf8>> | acc], line, col + 1)
  end

  defp take_string("", acc, line, col) do
    {acc |> Enum.reverse() |> IO.iodata_to_binary(), "", line, col}
  end

  defp take_while(<<c::utf8, rest::binary>>, fun, acc) do
    if fun.(c) do
      take_while(rest, fun, [c | acc])
    else
      {acc |> Enum.reverse() |> List.to_string(), <<c::utf8, rest::binary>>}
    end
  end

  defp take_while("", _fun, acc) do
    {acc |> Enum.reverse() |> List.to_string(), ""}
  end
end
