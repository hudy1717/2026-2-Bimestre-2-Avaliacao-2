defmodule Barbeiro do
  @moduledoc "Gerencia a sala de espera e um único processo que realiza os cortes."
  use GenServer

  def iniciar(cadeiras, corte, registro \\ nil)
      when is_integer(cadeiras) and cadeiras >= 0 and is_function(corte, 1) do
    GenServer.start_link(__MODULE__, {cadeiras, corte, registro})
  end

  def chegar(barbearia, id), do: GenServer.call(barbearia, {:chegar, id}, :infinity)

  def executar(opcoes \\ []) do
    cadeiras = Keyword.get(opcoes, :cadeiras, 3)
    clientes = Keyword.get(opcoes, :clientes, 7)
    registro = Keyword.get(opcoes, :registro)
    chegada = Keyword.get(opcoes, :chegada, fn id -> Process.sleep(rem(id * 7, 4) * 8) end)
    corte = Keyword.get(opcoes, :corte, fn _id -> Process.sleep(45) end)

    unless Enum.all?([cadeiras, clientes], &(is_integer(&1) and &1 >= 0)) do
      raise ArgumentError, "informe quantidades de cadeiras e clientes não negativas"
    end

    {:ok, barbearia} = iniciar(cadeiras, corte, registro)

    try do
      tarefas =
        for id <- 1..clientes//1 do
          Task.async(fn ->
            chegada.(id)
            {id, chegar(barbearia, id)}
          end)
        end

      tarefas |> Task.await_many(:infinity) |> Map.new()
    after
      GenServer.stop(barbearia)
    end
  end

  @impl true
  def init({cadeiras, corte, registro}) do
    barbearia = self()
    barbeiro = spawn_link(fn -> aguardar_corte(barbearia, corte) end)
    Registro.emitir(registro, {:dormindo, barbeiro}, "Barbeiro dorme à espera de clientes.")

    {:ok,
     %{cadeiras: cadeiras, fila: :queue.new(), atual: nil, barbeiro: barbeiro, registro: registro}}
  end

  @impl true
  def handle_call({:chegar, id}, de, estado) do
    ocupacao = :queue.len(estado.fila)

    Registro.emitir(
      estado.registro,
      {:chegou, id},
      "Cliente #{id} chegou. Espera #{ocupacao}/#{estado.cadeiras}."
    )

    cond do
      estado.atual == nil ->
        {:noreply, iniciar_corte(estado, de, id)}

      ocupacao < estado.cadeiras ->
        Registro.emitir(
          estado.registro,
          {:aguarda, id, ocupacao + 1},
          "Cliente #{id} aguarda. Espera #{ocupacao + 1}/#{estado.cadeiras}."
        )

        {:noreply, %{estado | fila: :queue.in({de, id}, estado.fila)}}

      true ->
        Registro.emitir(
          estado.registro,
          {:rejeitado, id},
          "Cliente #{id} saiu. Espera cheia (#{ocupacao}/#{estado.cadeiras})."
        )

        {:reply, :lotado, estado}
    end
  end

  @impl true
  def handle_info(
        {:corte_concluido, barbeiro, ref},
        %{barbeiro: barbeiro, atual: {de, id, ref}} = estado
      ) do
    Registro.emitir(
      estado.registro,
      {:fim_corte, id},
      "Barbeiro terminou o corte do cliente #{id}."
    )

    GenServer.reply(de, :atendido)

    case :queue.out(estado.fila) do
      {{:value, {proximo, cliente}}, fila} ->
        {:noreply, iniciar_corte(%{estado | fila: fila}, proximo, cliente)}

      {:empty, _} ->
        Registro.emitir(estado.registro, {:dormindo, barbeiro}, "Barbeiro voltou a dormir.")
        {:noreply, %{estado | atual: nil}}
    end
  end

  @impl true
  def terminate(_motivo, estado) do
    monitor = Process.monitor(estado.barbeiro)

    if estado.atual == nil do
      send(estado.barbeiro, :encerrar)
    else
      # Uma parada antecipada precisa interromper o corte e liberar o processo.
      Process.unlink(estado.barbeiro)
      Process.exit(estado.barbeiro, :shutdown)
    end

    receive do
      {:DOWN, ^monitor, :process, _, _} -> :ok
    end
  end

  defp iniciar_corte(estado, de, id) do
    ref = make_ref()
    ocupacao = :queue.len(estado.fila)

    Registro.emitir(
      estado.registro,
      {:inicio_corte, id, ocupacao},
      "Barbeiro começou o corte do cliente #{id}. Espera #{ocupacao}/#{estado.cadeiras}."
    )

    send(estado.barbeiro, {:cortar, id, ref})
    %{estado | atual: {de, id, ref}}
  end

  defp aguardar_corte(barbearia, corte) do
    receive do
      {:cortar, id, ref} ->
        corte.(id)
        send(barbearia, {:corte_concluido, self(), ref})
        aguardar_corte(barbearia, corte)

      :encerrar ->
        :ok
    end
  end
end
