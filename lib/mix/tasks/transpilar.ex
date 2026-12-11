defmodule Mix.Tasks.Transpilar do
  use Mix.Task

  @shortdoc "Transpila um arquivo Elixir para Ruby"

  @moduledoc """
  Transpila um arquivo Elixir para Ruby.

      mix transpilar caminho/arquivo.ex

  O arquivo Ruby e gravado ao lado do arquivo de entrada, com a extensao .rb.
  """

  @impl Mix.Task
  def run([caminho]) do
    Mix.Task.run("compile")

    case File.read(caminho) do
      {:ok, source} ->
        case Transpilador.Codegen.transpilar(source) do
          {:ok, ruby} ->
            destino = Path.rootname(caminho) <> ".rb"
            File.write!(destino, ruby)
            Mix.shell().info("Ruby gerado em #{destino}")

          {:error, mensagem} ->
            Mix.raise("Erro ao transpilar: #{mensagem}")
        end

      {:error, motivo} ->
        Mix.raise("Nao foi possivel ler #{caminho}: #{:file.format_error(motivo)}")
    end
  end

  def run(_), do: Mix.raise("Uso: mix transpilar caminho/arquivo.ex")
end
