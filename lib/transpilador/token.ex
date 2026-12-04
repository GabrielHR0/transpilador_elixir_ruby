defmodule Transpilador.Token do
  @moduledoc "Representa um token léxico produzido pelo Lexer."

  defstruct [:type, :lexeme, :literal, :line, :column]

  @type type ::
          :identifier
          | :integer
          | :float
          | :string_start
          | :string_part
          | :string_end
          | :interpolation_start
          | :interpolation_end
          | :sigil_start
          | :sigil_part
          | :sigil_end
          | :char
          | :atom
          | :eof
          | :plus
          | :minus
          | :star
          | :slash
          | :equal
          | :left_paren
          | :right_paren
          | :comma
          | :dot
          | :at
          | :left_bracket
          | :right_bracket
          | :left_brace
          | :right_brace
          | :semicolon
          | :percent
          | :equal_equal
          | :equal_equal_equal
          | :not_equal
          | :not_equal_equal
          | :less
          | :less_equal
          | :greater
          | :greater_equal
          | :binary_concat
          | :list_concat
          | :list_subtract
          | :and_and
          | :or_or
          | :bang
          | :amp
          | :bar
          | :pipe
          | :bitwise_and
          | :bitwise_or
          | :bitwise_xor
          | :bitwise_not
          | :bitwise_shift_left
          | :bitwise_shift_right
          | :shift_left
          | :shift_right
          | :arrow
          | :left_arrow
          | :stab
          | :tilde
          | :tilde_arrow
          | :arrow_tilde
          | :match_op
          | :type_op
          | :colon
          | :power
          | :range
          | :pin
          | :default
          | true
          | false
          | nil
          | :when
          | :and
          | :or
          | :not
          | :in
          | :fn
          | :do
          | :end
          | :catch
          | :rescue
          | :after
          | :else

  @type t :: %__MODULE__{
          type: type(),
          lexeme: String.t(),
          literal: term(),
          line: pos_integer(),
          column: pos_integer()
        }

  @doc "Constrói um token."
  @spec new(type(), String.t(), term(), pos_integer(), pos_integer()) :: t()
  def new(type, lexeme, literal, line, column) do
    %__MODULE__{type: type, lexeme: lexeme, literal: literal, line: line, column: column}
  end
end
