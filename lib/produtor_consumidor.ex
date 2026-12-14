defmodule ProdutorConsumidor do
  @moduledoc "Coordena um buffer FIFO limitado e a espera de produtores e consumidores."
  use GenServer

  def iniciar(capacidade, registro \\ nil) when is_integer(capacidade) and capacidade > 0 do
    GenServer.start_link(__MODULE__, {capacidade, registro})
  end

  def produzir(buffer, item), do: GenServer.call(buffer, {:produzir, item}, :infinity)
  def consumir(buffer, id), do: GenServer.call(buffer, {:consumir, id}, :infinity)
  def fechar(buffer), do: GenServer.call(buffer, :fechar)

  def executar(opcoes \\ []) do
    produtores = Keyword.get(opcoes, :produtores, 3)
    consumidores = Keyword.get(opcoes, :consumidores, 2)
    capacidade = Keyword.get(opcoes, :capacidade, 2)
    quantidade = Keyword.get(opcoes, :itens_por_produtor, 4)
    registro = Keyword.get(opcoes, :registro)
    pausa = Keyword.get(opcoes, :apos_consumir, fn -> Process.sleep(15) end)

    unless Enum.all?([produtores, consumidores, capacidade], &(is_integer(&1) and &1 > 0)) and
             is_integer(quantidade) and quantidade >= 0 do
      raise ArgumentError,
            "informe participantes e capacidade positivos e quantidade de itens não negativa"
    end

    {:ok, buffer} = iniciar(capacidade, registro)

    try do
      receptores =
        for id <- 1..consumidores, do: Task.async(fn -> recolher(buffer, id, pausa, []) end)

      emissores =
        for id <- 1..produtores do
          Task.async(fn ->
            for sequencia <- 1..quantidade//1 do
              :ok = produzir(buffer, {id, sequencia})
            end
          end)
        end

      Task.await_many(emissores, :infinity)
      :ok = fechar(buffer)
      receptores |> Task.await_many(:infinity) |> Enum.concat()
    after
      GenServer.stop(buffer)
    end
  end

  defp recolher(buffer, id, pausa, recebidos) do
    case consumir(buffer, id) do
      {:ok, item} ->
        pausa.()
        recolher(buffer, id, pausa, [item | recebidos])

      :fim ->
        Enum.reverse(recebidos)
    end
  end

  @impl true
  def init({capacidade, registro}) do
    {:ok,
     %{
       capacidade: capacidade,
       ocupacao: 0,
       itens: :queue.new(),
       produtores: :queue.new(),
       consumidores: :queue.new(),
       fechado: false,
       registro: registro
     }}
  end

  @impl true
  def handle_call({:produzir, _item}, _de, %{fechado: true} = estado) do
    {:reply, {:erro, :fechado}, estado}
  end

  def handle_call({:produzir, item}, de, estado) do
    if estado.ocupacao == estado.capacidade do
      Registro.emitir(
        estado.registro,
        {:produtor_aguarda, item},
        "Buffer cheio. Produção de #{inspect(item)} aguarda vaga."
      )
    end

    produtores = :queue.in({de, item}, estado.produtores)
    {:noreply, atender(%{estado | produtores: produtores})}
  end

  def handle_call({:consumir, id}, de, estado) do
    if estado.ocupacao == 0 and not estado.fechado do
      Registro.emitir(
        estado.registro,
        {:consumidor_aguarda, id},
        "Buffer vazio. Consumidor #{id} aguarda item."
      )
    end

    consumidores = :queue.in({de, id}, estado.consumidores)
    {:noreply, atender(%{estado | consumidores: consumidores})}
  end

  def handle_call(:fechar, _de, estado) do
    for {de, _item} <- :queue.to_list(estado.produtores) do
      GenServer.reply(de, {:erro, :fechado})
    end

    Registro.emitir(
      estado.registro,
      :buffer_fechado,
      "Produção encerrada. Restam #{estado.ocupacao} itens no buffer."
    )

    {:reply, :ok, atender(%{estado | fechado: true, produtores: :queue.new()})}
  end

  defp atender(estado) do
    cond do
      estado.ocupacao > 0 and not :queue.is_empty(estado.consumidores) ->
        {{:value, {de, id}}, consumidores} = :queue.out(estado.consumidores)
        {{:value, item}, itens} = :queue.out(estado.itens)
        ocupacao = estado.ocupacao - 1

        Registro.emitir(
          estado.registro,
          {:consumido, id, item, ocupacao},
          "Consumidor #{id} retirou #{inspect(item)}. Buffer #{ocupacao}/#{estado.capacidade}."
        )

        GenServer.reply(de, {:ok, item})
        atender(%{estado | consumidores: consumidores, itens: itens, ocupacao: ocupacao})

      estado.ocupacao < estado.capacidade and not :queue.is_empty(estado.produtores) ->
        {{:value, {de, item}}, produtores} = :queue.out(estado.produtores)
        itens = :queue.in(item, estado.itens)
        ocupacao = estado.ocupacao + 1

        Registro.emitir(
          estado.registro,
          {:produzido, item, ocupacao},
          "Produziu #{inspect(item)}. Buffer #{ocupacao}/#{estado.capacidade}."
        )

        GenServer.reply(de, :ok)
        atender(%{estado | produtores: produtores, itens: itens, ocupacao: ocupacao})

      estado.fechado and estado.ocupacao == 0 ->
        for {de, id} <- :queue.to_list(estado.consumidores) do
          Registro.emitir(
            estado.registro,
            {:consumidor_encerrou, id},
            "Consumidor #{id} encerrou."
          )

          GenServer.reply(de, :fim)
        end

        %{estado | consumidores: :queue.new()}

      true ->
        estado
    end
  end
end
