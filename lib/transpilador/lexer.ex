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

  # Delimitadores de sigil e seus fechamentos (pareados) ou si mesmos (simetricos)
  @sigil_delims %{
    ?/ => ?/,
    ?| => ?|,
    ?" => ?",
    ?' => ?',
    ?( => ?),
    ?[ => ?],
    ?{ => ?},
    ?< => ?>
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

  # Sigil: ~r/.../, ~w[...], ~s"...", heredocs e interpolacao (minusculas)
  defp scan(<<?~, name, delimiter, rest::binary>>, line, col, acc)
       when (name in ?a..?z or name in ?A..?Z) and is_map_key(@sigil_delims, delimiter) do
    {tokens_rev, leftover, new_line, new_col} = scan_sigil(rest, name, delimiter, line, col, [])
    scan(leftover, new_line, new_col, tokens_rev ++ acc)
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

  # Inteiros em outras bases: 0xFF, 0b1010, 0o17 (com underscores)
  defp scan(<<?0, prefix, rest::binary>>, line, col, acc)
       when prefix in [?x, ?X, ?b, ?B, ?o, ?O] do
    base = if prefix in [?x, ?X], do: 16, else: if(prefix in [?b, ?B], do: 2, else: 8)
    digito = if base == 16, do: &hex_digit?/1, else: &number_digit?/1
    {digits, leftover} = take_while(rest, digito, [])
    validar_digitos!(digits, line, col)
    validar_fim_numero!(leftover, line, col)

    valor =
      try do
        String.to_integer(String.replace(digits, "_", ""), base)
      rescue
        ArgumentError -> erro_numero!("digitos invalidos para a base #{base}", line, col)
      end

    lexeme = <<?0, prefix>> <> digits
    token = Token.new(:integer, lexeme, valor, line, col)
    scan(leftover, line, col + String.length(lexeme), [token | acc])
  end

  # Numeros decimais: 42, 1_000, 3.14, 1.5e10
  defp scan(<<c::utf8, _::binary>> = source, line, col, acc) when c in ?0..?9 do
    {int_part, rest} = take_while(source, &number_digit?/1, [])
    validar_digitos!(int_part, line, col)

    case rest do
      <<?., d::utf8, _::binary>> when d in ?0..?9 ->
        <<?., after_dot::binary>> = rest
        {frac, rest2} = take_while(after_dot, &number_digit?/1, [])
        validar_digitos!(frac, line, col)
        {exp, rest3} = take_exponent(rest2, line, col)
        validar_fim_numero!(rest3, line, col)

        lexeme = int_part <> "." <> frac <> exp
        limpo = String.replace(lexeme, "_", "")
        token = Token.new(:float, lexeme, parse_float!(limpo, line, col), line, col)
        scan(rest3, line, col + String.length(lexeme), [token | acc])

      <<e, _::binary>> when e in [?e, ?E] ->
        {exp, rest3} = take_exponent(rest, line, col)
        validar_fim_numero!(rest3, line, col)

        lexeme = int_part <> exp
        limpo = String.replace(lexeme, "_", "")
        token = Token.new(:float, lexeme, parse_float!(limpo, line, col), line, col)
        scan(rest3, line, col + String.length(lexeme), [token | acc])

      _ ->
        validar_fim_numero!(rest, line, col)
        valor = String.to_integer(String.replace(int_part, "_", ""))
        token = Token.new(:integer, int_part, valor, line, col)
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

  # Heredoc ainda nao suportado: falhar claramente em vez de gerar codigo errado.
  defp scan(<<?", ?", ?", _::binary>>, line, col, _acc) do
    raise "heredoc (\"\"\") ainda nao suportado na linha #{line}, coluna #{col}"
  end

  # String: "..." com escapes, multiplas linhas e interpolacao (#{...})
  defp scan(<<?", rest::binary>>, line, col, acc) do
    start = Token.new(:string_start, "\"", nil, line, col)

    {tokens_rev, leftover, new_line, new_col} =
      scan_string(rest, [], {line, col + 1}, line, col + 1, [start])

    scan(leftover, new_line, new_col, tokens_rev ++ acc)
  end

  # Identificador: comeca com letra ou _
  defp scan(<<c::utf8, _::binary>> = source, line, col, acc)
       when c in ?a..?z or c in ?A..?Z or c == ?_ do
    {lexeme, leftover} = take_while(source, &ident_char?/1, [])
    {lexeme, leftover} = take_ident_suffix(lexeme, leftover)
    type = Map.get(@keywords, lexeme, :identifier)
    token = Token.new(type, lexeme, nil, line, col)
    scan(leftover, line, col + String.length(lexeme), [token | acc])
  end

  defp scan(<<c::utf8, _::binary>>, line, col, _acc) do
    raise "caractere inesperado #{inspect(<<c::utf8>>)} na linha #{line}, coluna #{col}"
  end

  defp ident_char?(c), do: c in ?a..?z or c in ?A..?Z or c in ?0..?9 or c == ?_

  # Identificadores podem terminar em ? ou ! (ex.: valido?, salvar!)
  defp take_ident_suffix(name, <<?!, ?=, _::binary>> = leftover), do: {name, leftover}
  defp take_ident_suffix(name, <<??, rest::binary>>), do: {name <> "?", rest}
  defp take_ident_suffix(name, <<?!, rest::binary>>), do: {name <> "!", rest}
  defp take_ident_suffix(name, leftover), do: {name, leftover}

  defp take_atom_suffix(name, <<c, rest::binary>>) when c in [??, ?!] do
    {name <> <<c>>, rest}
  end

  defp take_atom_suffix(name, leftover), do: {name, leftover}

  defp take_exponent(<<e, rest::binary>>, line, col) when e in [?e, ?E] do
    {sinal, resto} = take_exponent_sign(rest)
    {digits, leftover} = take_while(resto, &number_digit?/1, [])
    validar_digitos!(digits, line, col)
    {<<e>> <> sinal <> digits, leftover}
  end

  defp take_exponent(rest, _line, _col), do: {"", rest}

  defp take_exponent_sign(<<s, rest::binary>>) when s in [?+, ?-], do: {<<s>>, rest}
  defp take_exponent_sign(rest), do: {"", rest}

  defp number_digit?(c), do: c in ?0..?9 or c == ?_

  defp hex_digit?(c) do
    c in ?0..?9 or c in ?a..?f or c in ?A..?F or c == ?_
  end

  defp validar_digitos!("", line, col) do
    erro_numero!("numero incompleto", line, col)
  end

  defp validar_digitos!(digits, line, col) do
    if String.starts_with?(digits, "_") or String.ends_with?(digits, "_") or
         String.contains?(digits, "__") do
      erro_numero!("uso invalido de underscore no numero", line, col)
    end
  end

  defp validar_fim_numero!(<<c::utf8, _::binary>>, line, col)
       when c in ?a..?z or c in ?A..?Z or c == ?_ do
    erro_numero!("sufixo invalido depois do numero", line, col)
  end

  defp validar_fim_numero!(_rest, _line, _col), do: :ok

  defp parse_float!(texto, line, col) do
    case Float.parse(texto) do
      {valor, ""} -> valor
      _ -> erro_numero!("float invalido", line, col)
    end
  end

  defp erro_numero!(mensagem, line, col) do
    raise "#{mensagem} na linha #{line}, coluna #{col}"
  end

  defp escape_char(?n), do: 10
  defp escape_char(?t), do: 9
  defp escape_char(?r), do: 13
  defp escape_char(?s), do: 32
  defp escape_char(?0), do: 0
  defp escape_char(?\\), do: 92
  defp escape_char(?"), do: 34
  defp escape_char(c), do: c

  defp scan_string(<<?", rest::binary>>, chunk_rev, chunk_start, line, col, tokens_rev) do
    tokens_rev = flush_string_part(chunk_rev, chunk_start, tokens_rev)
    fim = Token.new(:string_end, "\"", nil, line, col)
    {[fim | tokens_rev], rest, line, col + 1}
  end

  defp scan_string(<<?#, ?{, rest::binary>>, chunk_rev, chunk_start, line, col, tokens_rev) do
    tokens_rev = flush_string_part(chunk_rev, chunk_start, tokens_rev)
    abre = Token.new(:interpolation_start, "\#{", nil, line, col)
    tokens_rev = [abre | tokens_rev]

    base_col = col + 2
    {leftover, fim_line, fim_col, fechou?} = find_interp_end(rest, 0, line, base_col)
    fecho_tamanho = if fechou?, do: 1, else: 0
    corpo_tamanho = byte_size(rest) - byte_size(leftover) - fecho_tamanho
    corpo = binary_part(rest, 0, corpo_tamanho)

    tokens_internos =
      corpo
      |> tokenize()
      |> offset_tokens(line, base_col)

    tokens_rev = Enum.reduce(tokens_internos, tokens_rev, fn t, acc -> [t | acc] end)
    fecha = Token.new(:interpolation_end, "}", nil, fim_line, fim_col - 1)
    tokens_rev = [fecha | tokens_rev]

    scan_string(leftover, [], {fim_line, fim_col}, fim_line, fim_col, tokens_rev)
  end

  defp scan_string(<<?\\, ?\n, rest::binary>>, chunk_rev, chunk_start, line, _col, tokens_rev) do
    scan_string(rest, [<<?\\, ?\n>> | chunk_rev], chunk_start, line + 1, 1, tokens_rev)
  end

  defp scan_string(<<?\\, c, rest::binary>>, chunk_rev, chunk_start, line, col, tokens_rev) do
    scan_string(rest, [<<?\\, c>> | chunk_rev], chunk_start, line, col + 2, tokens_rev)
  end

  defp scan_string(<<?\n, rest::binary>>, chunk_rev, chunk_start, line, _col, tokens_rev) do
    scan_string(rest, ["\n" | chunk_rev], chunk_start, line + 1, 1, tokens_rev)
  end

  defp scan_string(<<c::utf8, rest::binary>>, chunk_rev, chunk_start, line, col, tokens_rev) do
    scan_string(rest, [<<c::utf8>> | chunk_rev], chunk_start, line, col + 1, tokens_rev)
  end

  defp scan_string("", chunk_rev, chunk_start, line, col, tokens_rev) do
    tokens_rev = flush_string_part(chunk_rev, chunk_start, tokens_rev)
    {tokens_rev, "", line, col}
  end

  defp flush_string_part([], _start, tokens_rev), do: tokens_rev

  defp flush_string_part(chunk_rev, {start_line, start_col}, tokens_rev) do
    raw = chunk_rev |> Enum.reverse() |> IO.iodata_to_binary()
    parte = Token.new(:string_part, raw, Macro.unescape_string(raw), start_line, start_col)
    [parte | tokens_rev]
  end

  defp offset_tokens(tokens, base_line, base_col) do
    tokens
    |> Enum.reject(&(&1.type == :eof))
    |> Enum.map(fn token ->
      abs_line = base_line + token.line - 1
      abs_col = if token.line == 1, do: base_col + token.column - 1, else: token.column
      %{token | line: abs_line, column: abs_col}
    end)
  end

  defp find_interp_end(<<?}, rest::binary>>, 0, line, col) do
    {rest, line, col + 1, true}
  end

  defp find_interp_end(<<?}, rest::binary>>, depth, line, col) do
    find_interp_end(rest, depth - 1, line, col + 1)
  end

  defp find_interp_end(<<?{, rest::binary>>, depth, line, col) do
    find_interp_end(rest, depth + 1, line, col + 1)
  end

  defp find_interp_end(<<?", rest::binary>>, depth, line, col) do
    {rest2, line2, col2} = skip_double_string(rest, line, col + 1)
    find_interp_end(rest2, depth, line2, col2)
  end

  defp find_interp_end(<<?\n, rest::binary>>, depth, line, _col) do
    find_interp_end(rest, depth, line + 1, 1)
  end

  defp find_interp_end(<<_c::utf8, rest::binary>>, depth, line, col) do
    find_interp_end(rest, depth, line, col + 1)
  end

  defp find_interp_end("", _depth, line, col), do: {"", line, col, false}

  defp skip_double_string(<<?", rest::binary>>, line, col), do: {rest, line, col + 1}

  defp skip_double_string(<<?\\, _c, rest::binary>>, line, col) do
    skip_double_string(rest, line, col + 2)
  end

  defp skip_double_string(<<?#, ?{, rest::binary>>, line, col) do
    {rest2, line2, col2, _fechou?} = find_interp_end(rest, 0, line, col + 2)
    skip_double_string(rest2, line2, col2)
  end

  defp skip_double_string(<<?\n, rest::binary>>, line, _col) do
    skip_double_string(rest, line + 1, 1)
  end

  defp skip_double_string(<<_c::utf8, rest::binary>>, line, col) do
    skip_double_string(rest, line, col + 1)
  end

  defp skip_double_string("", line, col), do: {"", line, col}

  defp scan_sigil(rest, name, delimiter, line, col, tokens_rev) do
    triple = <<delimiter, delimiter, delimiter>>

    if delimiter in [?", ?'] and String.starts_with?(rest, <<delimiter, delimiter>>) do
      <<_::binary-size(2), body::binary>> = rest
      start = Token.new(:sigil_start, <<?~, name>> <> triple, nil, line, col)

      sigil_loop_heredoc(body, delimiter, name, [], {line, col + 5}, line, col + 5, [
        start | tokens_rev
      ])
    else
      close = Map.fetch!(@sigil_delims, delimiter)
      paired? = close != delimiter
      start = Token.new(:sigil_start, <<?~, name, delimiter>>, nil, line, col)

      sigil_loop(rest, delimiter, close, paired?, 0, name, [], {line, col + 3}, line, col + 3, [
        start | tokens_rev
      ])
    end
  end

  defp sigil_loop(
         <<c::utf8, rest::binary>>,
         _open,
         close,
         true,
         0,
         _name,
         chunk_rev,
         chunk_start,
         line,
         col,
         tokens_rev
       )
       when c == close do
    sigil_finish(rest, c, chunk_rev, chunk_start, line, col, tokens_rev)
  end

  defp sigil_loop(
         <<c::utf8, rest::binary>>,
         open,
         close,
         true,
         depth,
         name,
         chunk_rev,
         chunk_start,
         line,
         col,
         tokens_rev
       )
       when c == close do
    sigil_loop(
      rest,
      open,
      close,
      true,
      depth - 1,
      name,
      [<<c::utf8>> | chunk_rev],
      chunk_start,
      line,
      col + 1,
      tokens_rev
    )
  end

  defp sigil_loop(
         <<c::utf8, rest::binary>>,
         open,
         close,
         true,
         depth,
         name,
         chunk_rev,
         chunk_start,
         line,
         col,
         tokens_rev
       )
       when c == open do
    sigil_loop(
      rest,
      open,
      close,
      true,
      depth + 1,
      name,
      [<<c::utf8>> | chunk_rev],
      chunk_start,
      line,
      col + 1,
      tokens_rev
    )
  end

  defp sigil_loop(
         <<c::utf8, rest::binary>>,
         _open,
         close,
         false,
         _depth,
         _name,
         chunk_rev,
         chunk_start,
         line,
         col,
         tokens_rev
       )
       when c == close do
    sigil_finish(rest, c, chunk_rev, chunk_start, line, col, tokens_rev)
  end

  defp sigil_loop(
         <<?#, ?{, rest::binary>>,
         open,
         close,
         paired?,
         depth,
         name,
         chunk_rev,
         chunk_start,
         line,
         col,
         tokens_rev
       )
       when name in ?a..?z do
    tokens_rev = flush_sigil_part(chunk_rev, chunk_start, tokens_rev)
    abre = Token.new(:interpolation_start, "\#{", nil, line, col)
    tokens_rev = [abre | tokens_rev]

    base_col = col + 2
    {leftover, fim_line, fim_col, fechou?} = find_interp_end(rest, 0, line, base_col)
    fecho_tamanho = if fechou?, do: 1, else: 0
    corpo_tamanho = byte_size(rest) - byte_size(leftover) - fecho_tamanho
    corpo = binary_part(rest, 0, corpo_tamanho)

    tokens_internos = corpo |> tokenize() |> offset_tokens(line, base_col)
    tokens_rev = Enum.reduce(tokens_internos, tokens_rev, fn t, a -> [t | a] end)
    fecha = Token.new(:interpolation_end, "}", nil, fim_line, fim_col - 1)
    tokens_rev = [fecha | tokens_rev]

    sigil_loop(
      leftover,
      open,
      close,
      paired?,
      depth,
      name,
      [],
      {fim_line, fim_col},
      fim_line,
      fim_col,
      tokens_rev
    )
  end

  defp sigil_loop(
         <<?\\, ?\n, rest::binary>>,
         open,
         close,
         paired?,
         depth,
         name,
         chunk_rev,
         chunk_start,
         line,
         _col,
         tokens_rev
       ) do
    sigil_loop(
      rest,
      open,
      close,
      paired?,
      depth,
      name,
      [<<?\\, ?\n>> | chunk_rev],
      chunk_start,
      line + 1,
      1,
      tokens_rev
    )
  end

  defp sigil_loop(
         <<?\\, e::utf8, rest::binary>>,
         open,
         close,
         paired?,
         depth,
         name,
         chunk_rev,
         chunk_start,
         line,
         col,
         tokens_rev
       ) do
    sigil_loop(
      rest,
      open,
      close,
      paired?,
      depth,
      name,
      [<<?\\, e::utf8>> | chunk_rev],
      chunk_start,
      line,
      col + 2,
      tokens_rev
    )
  end

  defp sigil_loop(
         <<?\n, rest::binary>>,
         open,
         close,
         paired?,
         depth,
         name,
         chunk_rev,
         chunk_start,
         line,
         _col,
         tokens_rev
       ) do
    sigil_loop(
      rest,
      open,
      close,
      paired?,
      depth,
      name,
      ["\n" | chunk_rev],
      chunk_start,
      line + 1,
      1,
      tokens_rev
    )
  end

  defp sigil_loop(
         <<c::utf8, rest::binary>>,
         open,
         close,
         paired?,
         depth,
         name,
         chunk_rev,
         chunk_start,
         line,
         col,
         tokens_rev
       ) do
    sigil_loop(
      rest,
      open,
      close,
      paired?,
      depth,
      name,
      [<<c::utf8>> | chunk_rev],
      chunk_start,
      line,
      col + 1,
      tokens_rev
    )
  end

  defp sigil_loop(
         "",
         _open,
         _close,
         _paired?,
         _depth,
         _name,
         chunk_rev,
         chunk_start,
         line,
         col,
         tokens_rev
       ) do
    tokens_rev = flush_sigil_part(chunk_rev, chunk_start, tokens_rev)
    {tokens_rev, "", line, col}
  end

  defp sigil_finish(rest, close_byte, chunk_rev, chunk_start, line, col, tokens_rev) do
    tokens_rev = flush_sigil_part(chunk_rev, chunk_start, tokens_rev)
    {mods, leftover, mod_col} = take_modifiers(rest, [], col + 1)
    fim = Token.new(:sigil_end, <<close_byte>> <> mods, nil, line, col)
    {[fim | tokens_rev], leftover, line, mod_col}
  end

  defp flush_sigil_part([], _start, tokens_rev), do: tokens_rev

  defp flush_sigil_part(chunk_rev, {start_line, start_col}, tokens_rev) do
    raw = chunk_rev |> Enum.reverse() |> IO.iodata_to_binary()
    parte = Token.new(:sigil_part, raw, raw, start_line, start_col)
    [parte | tokens_rev]
  end

  defp sigil_loop_heredoc(rest, delimiter, name, chunk_rev, chunk_start, line, col, tokens_rev) do
    triple = <<delimiter, delimiter, delimiter>>

    cond do
      String.starts_with?(rest, triple) ->
        <<_::binary-size(3), leftover::binary>> = rest
        tokens_rev = flush_sigil_part(chunk_rev, chunk_start, tokens_rev)
        {mods, leftover2, mod_col} = take_modifiers(leftover, [], col + 3)
        fim = Token.new(:sigil_end, triple <> mods, nil, line, col)
        {[fim | tokens_rev], leftover2, line, mod_col}

      rest == "" ->
        tokens_rev = flush_sigil_part(chunk_rev, chunk_start, tokens_rev)
        {tokens_rev, "", line, col}

      match?(<<?#, ?{, _::binary>>, rest) and name in ?a..?z ->
        <<?#, ?{, r::binary>> = rest
        tokens_rev = flush_sigil_part(chunk_rev, chunk_start, tokens_rev)
        abre = Token.new(:interpolation_start, "\#{", nil, line, col)
        tokens_rev = [abre | tokens_rev]

        base_col = col + 2
        {leftover, fim_line, fim_col, fechou?} = find_interp_end(r, 0, line, base_col)
        fecho_tamanho = if fechou?, do: 1, else: 0
        corpo_tamanho = byte_size(r) - byte_size(leftover) - fecho_tamanho
        corpo = binary_part(r, 0, corpo_tamanho)

        tokens_internos = corpo |> tokenize() |> offset_tokens(line, base_col)
        tokens_rev = Enum.reduce(tokens_internos, tokens_rev, fn t, a -> [t | a] end)
        fecha = Token.new(:interpolation_end, "}", nil, fim_line, fim_col - 1)
        tokens_rev = [fecha | tokens_rev]

        sigil_loop_heredoc(
          leftover,
          delimiter,
          name,
          [],
          {fim_line, fim_col},
          fim_line,
          fim_col,
          tokens_rev
        )

      true ->
        case rest do
          <<?\\, ?\n, r::binary>> ->
            sigil_loop_heredoc(
              r,
              delimiter,
              name,
              [<<?\\, ?\n>> | chunk_rev],
              chunk_start,
              line + 1,
              1,
              tokens_rev
            )

          <<?\\, e::utf8, r::binary>> ->
            sigil_loop_heredoc(
              r,
              delimiter,
              name,
              [<<?\\, e::utf8>> | chunk_rev],
              chunk_start,
              line,
              col + 2,
              tokens_rev
            )

          <<?\n, r::binary>> ->
            sigil_loop_heredoc(
              r,
              delimiter,
              name,
              ["\n" | chunk_rev],
              chunk_start,
              line + 1,
              1,
              tokens_rev
            )

          <<c::utf8, r::binary>> ->
            sigil_loop_heredoc(
              r,
              delimiter,
              name,
              [<<c::utf8>> | chunk_rev],
              chunk_start,
              line,
              col + 1,
              tokens_rev
            )
        end
    end
  end

  defp take_modifiers(<<c::utf8, rest::binary>>, acc, col) when c in ?a..?z or c in ?A..?Z do
    take_modifiers(rest, [c | acc], col + 1)
  end

  defp take_modifiers(rest, acc, col) do
    {acc |> Enum.reverse() |> List.to_string(), rest, col}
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
