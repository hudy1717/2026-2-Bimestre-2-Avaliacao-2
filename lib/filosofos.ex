defmodule Filosofos do
  @moduledoc "Coordena a reserva dos dois garfos por filósofo em ordem FIFO."
  use GenServer

  def iniciar(quantidade, registro \\ nil)
      when is_integer(quantidade) and quantidade >= 2 do
    GenServer.start_link(__MODULE__, {quantidade, registro})
  end

  def pedir_garfos(mesa, filosofo), do: GenServer.call(mesa, {:pedir, filosofo}, :infinity)
  def liberar_garfos(mesa), do: GenServer.call(mesa, :liberar)

  def executar(opcoes \\ []) do
    quantidade = Keyword.get(opcoes, :filosofos, 5)
    refeicoes = Keyword.get(opcoes, :refeicoes, 3)
    registro = Keyword.get(opcoes, :registro)
    pensar = Keyword.get(opcoes, :pensar, fn -> Process.sleep(10) end)
    comer = Keyword.get(opcoes, :comer, fn -> Process.sleep(25) end)

    unless is_integer(quantidade) and quantidade >= 2 and is_integer(refeicoes) and
             refeicoes >= 0 do
      raise ArgumentError, "informe pelo menos dois filósofos e refeições não negativas"
    end

    {:ok, mesa} = iniciar(quantidade, registro)

    try do
      tarefas =
        for id <- 1..quantidade do
          Task.async(fn ->
            for numero <- 1..refeicoes//1 do
              Registro.emitir(registro, {:pensando, id}, "Filósofo #{id} pensa.")
              pensar.()
              {:ok, _garfos} = pedir_garfos(mesa, id)

              try do
                comer.()
              after
                :ok = liberar_garfos(mesa)
              end

              Registro.emitir(
                registro,
                {:refeicao, id, numero},
                "Filósofo #{id} concluiu a refeição #{numero}."
              )
            end

            {id, refeicoes}
          end)
        end

      tarefas |> Task.await_many(:infinity) |> Map.new()
    after
      GenServer.stop(mesa)
    end
  end

  @impl true
  def init({quantidade, registro}) do
    {:ok,
     %{
       quantidade: quantidade,
       registro: registro,
       fila: :queue.new(),
       ocupados: MapSet.new(),
       comendo: %{}
     }}
  end

  @impl true
  def handle_call({:pedir, id}, {pid, _} = de, estado) do
    cond do
      not is_integer(id) or id < 1 or id > estado.quantidade ->
        {:reply, {:erro, :filosofo_invalido}, estado}

      Map.has_key?(estado.comendo, pid) ->
        {:reply, {:erro, :ja_possui_garfos}, estado}

      true ->
        garfos = [id, rem(id, estado.quantidade) + 1]

        Registro.emitir(
          estado.registro,
          {:pedido, id},
          "Filósofo #{id} pediu os garfos #{inspect(garfos)}."
        )

        fila = :queue.in({de, id, garfos}, estado.fila)
        {:noreply, atender(%{estado | fila: fila})}
    end
  end

  def handle_call(:liberar, {pid, _}, estado) do
    case Map.pop(estado.comendo, pid) do
      {nil, _} ->
        {:reply, {:erro, :sem_garfos}, estado}

      {{id, garfos}, comendo} ->
        ocupados = MapSet.difference(estado.ocupados, MapSet.new(garfos))

        Registro.emitir(
          estado.registro,
          {:liberados, id, garfos},
          "Filósofo #{id} liberou os garfos #{inspect(garfos)}."
        )

        {:reply, :ok, atender(%{estado | comendo: comendo, ocupados: ocupados})}
    end
  end

  defp atender(estado) do
    case :queue.out(estado.fila) do
      {{:value, {{pid, _} = de, id, garfos}}, restante} ->
        par = MapSet.new(garfos)

        # Um pedido bloqueado fica na cabeça da fila e não reserva nenhum garfo.
        if MapSet.disjoint?(par, estado.ocupados) do
          Registro.emitir(
            estado.registro,
            {:comendo, id, garfos},
            "Filósofo #{id} come com os garfos #{inspect(garfos)}."
          )

          GenServer.reply(de, {:ok, garfos})

          atender(%{
            estado
            | fila: restante,
              ocupados: MapSet.union(estado.ocupados, par),
              comendo: Map.put(estado.comendo, pid, {id, garfos})
          })
        else
          estado
        end

      {:empty, _} ->
        estado
    end
  end
end
