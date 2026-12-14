defmodule Demonstracao do
  @moduledoc "Demonstrações com mensagens em português."

  def executar("todos") do
    Enum.each(["filosofos", "produtor-consumidor", "leitor-escritor", "barbeiro"], &executar/1)
  end

  def executar("filosofos") do
    IO.puts("\nJantar dos filósofos")
    refeicoes = Filosofos.executar(registro: &mostrar/2)
    IO.puts("Jantar encerrado. Refeições por filósofo: #{inspect(Enum.sort(refeicoes))}.")
  end

  def executar("produtor-consumidor") do
    IO.puts("\nProdutor e consumidor")
    itens = ProdutorConsumidor.executar(registro: &mostrar/2)
    IO.puts("Todos os consumidores encerraram. Itens consumidos: #{length(itens)}.")
  end

  def executar("leitor-escritor") do
    IO.puts("\nLeitor e escritor")
    resultado = LeitorEscritor.executar(registro: &mostrar/2)
    IO.puts("Leitores e escritores encerraram. Valor final: #{resultado.valor_final}.")
  end

  def executar("barbeiro") do
    IO.puts("\nBarbeiro dorminhoco")
    clientes = Barbeiro.executar(registro: &mostrar/2)
    resumo = Enum.frequencies(Map.values(clientes))

    IO.puts(
      "Barbearia encerrada. Atendidos: #{Map.get(resumo, :atendido, 0)}. Rejeitados: #{Map.get(resumo, :lotado, 0)}."
    )
  end

  def executar(_problema) do
    Mix.raise("Use filosofos, produtor-consumidor, leitor-escritor, barbeiro ou todos.")
  end

  defp mostrar(_evento, mensagem), do: IO.puts(mensagem)
end
