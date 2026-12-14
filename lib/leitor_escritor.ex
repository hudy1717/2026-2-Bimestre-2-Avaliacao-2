defmodule LeitorEscritor do
  @moduledoc "Coordena acesso FIFO a um valor compartilhado, com leituras simultâneas."
  use GenServer

  def iniciar(valor, registro \\ nil), do: GenServer.start_link(__MODULE__, {valor, registro})

  def solicitar(recurso, tipo, id) when tipo in [:leitura, :escrita] do
    GenServer.call(recurso, {:solicitar, tipo, id}, :infinity)
  end

  def concluir_leitura(recurso), do: GenServer.call(recurso, :concluir_leitura)
  def concluir_escrita(recurso, valor), do: GenServer.call(recurso, {:concluir_escrita, valor})

  def executar(opcoes \\ []) do
    leitores = Keyword.get(opcoes, :leitores, 4)
    escritores = Keyword.get(opcoes, :escritores, 2)
    operacoes = Keyword.get(opcoes, :operacoes, 3)
    registro = Keyword.get(opcoes, :registro)
    pausa = Keyword.get(opcoes, :durante_acesso, fn -> Process.sleep(15) end)

    unless Enum.all?([leitores, escritores, operacoes], &(is_integer(&1) and &1 >= 0)) do
      raise ArgumentError, "informe quantidades de leitores, escritores e operações não negativas"
    end

    {:ok, recurso} = iniciar(0, registro)

    try do
      tarefas_leitura =
        for id <- 1..leitores//1 do
          Task.async(fn ->
            for _ <- 1..operacoes//1 do
              {:ok, valor} = solicitar(recurso, :leitura, id)

              try do
                pausa.()
                valor
              after
                :ok = concluir_leitura(recurso)
              end
            end
          end)
        end

      tarefas_escrita =
        for id <- 1..escritores//1 do
          Task.async(fn ->
            for _ <- 1..operacoes//1 do
              {:ok, valor} = solicitar(recurso, :escrita, id)
              pausa.()
              :ok = concluir_escrita(recurso, valor + 1)
            end
          end)
        end

      leituras = Task.await_many(tarefas_leitura, :infinity)
      Task.await_many(tarefas_escrita, :infinity)
      %{leituras: leituras, valor_final: GenServer.call(recurso, :valor_final)}
    after
      GenServer.stop(recurso)
    end
  end

  @impl true
  def init({valor, registro}) do
    {:ok, %{valor: valor, registro: registro, fila: :queue.new(), leitores: %{}, escritor: nil}}
  end

  @impl true
  def handle_call({:solicitar, tipo, id}, {pid, _} = de, estado) do
    if Map.has_key?(estado.leitores, pid) or match?({^pid, _}, estado.escritor) do
      {:reply, {:erro, :acesso_ja_concedido}, estado}
    else
      Registro.emitir(
        estado.registro,
        {:pedido, tipo, id},
        "Participante #{id} solicitou #{tipo}."
      )

      {:noreply, atender(%{estado | fila: :queue.in({de, tipo, id}, estado.fila)})}
    end
  end

  def handle_call(:concluir_leitura, {pid, _}, estado) do
    case Map.pop(estado.leitores, pid) do
      {nil, _} ->
        {:reply, {:erro, :sem_leitura}, estado}

      {id, leitores} ->
        Registro.emitir(
          estado.registro,
          {:fim_leitura, id},
          "Leitor #{id} terminou. Leitores ativos: #{map_size(leitores)}."
        )

        {:reply, :ok, atender(%{estado | leitores: leitores})}
    end
  end

  def handle_call({:concluir_escrita, valor}, {pid, _}, %{escritor: {pid, id}} = estado) do
    Registro.emitir(
      estado.registro,
      {:fim_escrita, id, valor},
      "Escritor #{id} terminou. Novo valor: #{inspect(valor)}."
    )

    {:reply, :ok, atender(%{estado | escritor: nil, valor: valor})}
  end

  def handle_call({:concluir_escrita, _valor}, _de, estado) do
    {:reply, {:erro, :sem_escrita}, estado}
  end

  def handle_call(:valor_final, _de, %{escritor: nil, leitores: leitores} = estado)
      when map_size(leitores) == 0 do
    {:reply, estado.valor, estado}
  end

  def handle_call(:valor_final, _de, estado), do: {:reply, {:erro, :ocupado}, estado}

  defp atender(%{escritor: {_pid, _id}} = estado), do: estado

  defp atender(estado) do
    case :queue.out(estado.fila) do
      {{:value, {{pid, _} = de, :leitura, id}}, fila} ->
        leitores = Map.put(estado.leitores, pid, id)

        Registro.emitir(
          estado.registro,
          {:inicio_leitura, id, estado.valor, map_size(leitores)},
          "Leitor #{id} começou com #{inspect(estado.valor)}. Leitores ativos: #{map_size(leitores)}."
        )

        GenServer.reply(de, {:ok, estado.valor})
        atender(%{estado | fila: fila, leitores: leitores})

      {{:value, {{pid, _} = de, :escrita, id}}, fila} when map_size(estado.leitores) == 0 ->
        Registro.emitir(
          estado.registro,
          {:inicio_escrita, id, estado.valor},
          "Escritor #{id} começou com #{inspect(estado.valor)}. Leitores ativos: 0."
        )

        GenServer.reply(de, {:ok, estado.valor})
        %{estado | fila: fila, escritor: {pid, id}}

      # Um escritor na cabeça da fila impede a entrada de leitores posteriores.
      _ ->
        estado
    end
  end
end
