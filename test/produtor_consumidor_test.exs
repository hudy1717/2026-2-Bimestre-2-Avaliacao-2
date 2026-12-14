defmodule ProdutorConsumidorTest do
  use ExUnit.Case, async: true
  alias ProdutorConsumidor, as: Buffer

  test "capacidade unitária bloqueia produtor e depois entrega os itens em ordem" do
    {:ok, buffer} = Buffer.iniciar(1, ApoioTeste.registro(self()))
    assert :ok = Buffer.produzir(buffer, :primeiro)
    produtor = Task.async(fn -> Buffer.produzir(buffer, :segundo) end)
    assert_receive {:evento, {:produtor_aguarda, :segundo}}
    assert Task.yield(produtor, 0) == nil
    assert Buffer.consumir(buffer, 1) == {:ok, :primeiro}
    assert Task.await(produtor, 1_000) == :ok
    assert Buffer.consumir(buffer, 1) == {:ok, :segundo}
    assert :ok = Buffer.fechar(buffer)
    assert Buffer.consumir(buffer, 1) == :fim
    GenServer.stop(buffer)
  end

  test "buffer vazio bloqueia consumidores e o fechamento libera quem ainda espera" do
    {:ok, buffer} = Buffer.iniciar(2, ApoioTeste.registro(self()))
    monitor = Process.monitor(buffer)
    primeiro = Task.async(fn -> Buffer.consumir(buffer, 1) end)
    assert_receive {:evento, {:consumidor_aguarda, 1}}
    segundo = Task.async(fn -> Buffer.consumir(buffer, 2) end)
    assert_receive {:evento, {:consumidor_aguarda, 2}}
    assert Task.yield(primeiro, 0) == nil
    assert :ok = Buffer.produzir(buffer, :item)
    assert Task.await(primeiro, 1_000) == {:ok, :item}
    assert Task.yield(segundo, 0) == nil
    assert :ok = Buffer.fechar(buffer)
    assert Task.await(segundo, 1_000) == :fim
    assert Buffer.produzir(buffer, :tarde) == {:erro, :fechado}
    assert :ok = GenServer.stop(buffer)
    assert_receive {:DOWN, ^monitor, :process, ^buffer, :normal}
  end

  test "fechamento preserva itens já inseridos e recusa inserções pendentes" do
    {:ok, buffer} = Buffer.iniciar(1, ApoioTeste.registro(self()))
    assert :ok = Buffer.produzir(buffer, :confirmado)
    pendente = Task.async(fn -> Buffer.produzir(buffer, :pendente) end)
    assert_receive {:evento, {:produtor_aguarda, :pendente}}
    assert :ok = Buffer.fechar(buffer)
    assert Task.await(pendente, 1_000) == {:erro, :fechado}
    assert Buffer.consumir(buffer, 1) == {:ok, :confirmado}
    assert Buffer.consumir(buffer, 1) == :fim
    GenServer.stop(buffer)
  end

  test "três produtores e quatro consumidores preservam FIFO, capacidade e todos os itens" do
    for capacidade <- [1, 3] do
      recebidos =
        Buffer.executar(
          produtores: 3,
          consumidores: 4,
          capacidade: capacidade,
          itens_por_produtor: 10,
          registro: ApoioTeste.registro(self()),
          apos_consumir: fn -> :ok end
        )

      esperados = for produtor <- 1..3, numero <- 1..10, do: {produtor, numero}
      assert Enum.sort(recebidos) == esperados

      {fila, encerrados} =
        Enum.reduce(ApoioTeste.eventos(), {[], []}, fn
          {:produzido, item, ocupacao}, {fila, fim} ->
            assert ocupacao == length(fila) + 1
            assert ocupacao in 1..capacidade
            {fila ++ [item], fim}

          {:consumido, _id, item, ocupacao}, {[primeiro | restante], fim} ->
            assert primeiro == item
            assert ocupacao == length(restante)
            {restante, fim}

          {:consumido, _, _, _}, {[], _} ->
            flunk("consumo de um buffer vazio")

          {:consumidor_encerrou, id}, {fila, fim} ->
            assert fila == []
            {fila, [id | fim]}

          _, estado ->
            estado
        end)

      assert fila == []
      assert Enum.sort(encerrados) == [1, 2, 3, 4]
    end
  end

  test "rodada sem produção acorda e encerra todos os consumidores" do
    assert Buffer.executar(itens_por_produtor: 0, consumidores: 3) == []
  end
end
