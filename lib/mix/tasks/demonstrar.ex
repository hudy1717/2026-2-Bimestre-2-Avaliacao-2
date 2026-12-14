defmodule Mix.Tasks.Demonstrar do
  use Mix.Task

  @shortdoc "Demonstra os quatro problemas clássicos de concorrência"

  @impl true
  def run([]), do: Demonstracao.executar("todos")
  def run([problema]), do: Demonstracao.executar(problema)
  def run(_), do: Mix.raise("Passe somente o nome de um problema.")
end
