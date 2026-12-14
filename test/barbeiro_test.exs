defmodule BarbeiroTest do
  use ExUnit.Case, async: true

  test "barbearia vazia começa em espera e encerra coordenador e barbeiro" do
    {:ok, loja} =
      Barbeiro.iniciar(3, fn _ -> flunk("corte sem cliente") end, ApoioTeste.registro(self()))

    assert_receive {:evento, {:dormindo, barbeiro}}
    monitor_loja = Process.monitor(loja)
    monitor_barbeiro = Process.monitor(barbeiro)
    assert :ok = GenServer.stop(loja)
    assert_receive {:DOWN, ^monitor_barbeiro, :process, ^barbeiro, :normal}
    assert_receive {:DOWN, ^monitor_loja, :process, ^loja, :normal}
    assert Barbeiro.executar(clientes: 0) == %{}
  end

  test "uma cadeira aceita um cliente na espera, rejeita o excedente e reabre após o corte" do
    {loja, barbeiro} = barbearia_controlada(1)
    primeiro = Task.async(fn -> Barbeiro.chegar(loja, 1) end)
    assert_receive {:evento, {:inicio_corte, 1, 0}}
    assert_receive {:cortando, ^barbeiro, 1}
    segundo = Task.async(fn -> Barbeiro.chegar(loja, 2) end)
    assert_receive {:evento, {:aguarda, 2, 1}}
    assert Barbeiro.chegar(loja, 3) == :lotado
    assert_receive {:evento, {:rejeitado, 3}}
    assert Task.yield(primeiro, 0) == nil
    assert Task.yield(segundo, 0) == nil
    refute_received {:evento, {:inicio_corte, 2, _}}

    send(barbeiro, {:concluir, 1})
    assert Task.await(primeiro, 1_000) == :atendido
    assert_receive {:evento, {:fim_corte, 1}}
    assert_receive {:evento, {:inicio_corte, 2, 0}}
    assert_receive {:cortando, ^barbeiro, 2}
    assert Task.yield(segundo, 0) == nil
    send(barbeiro, {:concluir, 2})
    assert Task.await(segundo, 1_000) == :atendido
    assert_receive {:evento, {:dormindo, ^barbeiro}}

    proximo = Task.async(fn -> Barbeiro.chegar(loja, 4) end)
    assert_receive {:cortando, ^barbeiro, 4}
    send(barbeiro, {:concluir, 4})
    assert Task.await(proximo, 1_000) == :atendido
    GenServer.stop(loja)
  end

  test "sete chegadas liberadas juntas respeitam três lugares de espera e a ordem da fila" do
    {loja, barbeiro} = barbearia_controlada(3)

    clientes =
      Map.new(1..7, fn id ->
        tarefa =
          Task.async(fn ->
            receive do
              :chegar -> Barbeiro.chegar(loja, id)
            end
          end)

        {id, tarefa}
      end)

    Enum.each(clientes, fn {_id, tarefa} -> send(tarefa.pid, :chegar) end)
    assert_receive {:evento, {:inicio_corte, primeiro, 0}}
    assert_receive {:cortando, ^barbeiro, ^primeiro}

    destinacoes =
      for _ <- 1..6 do
        receive do
          {:evento, {:aguarda, id, ocupacao}} -> {:espera, id, ocupacao}
          {:evento, {:rejeitado, id}} -> {:rejeitado, id}
        after
          1_000 -> flunk("cliente sem decisão de entrada")
        end
      end

    fila = for {:espera, id, _ocupacao} <- destinacoes, do: id
    assert for({:espera, _, ocupacao} <- destinacoes, do: ocupacao) == [1, 2, 3]
    rejeitados = for {:rejeitado, id} <- destinacoes, do: id
    assert length(rejeitados) == 3
    assert Enum.sort([primeiro | fila] ++ rejeitados) == Enum.to_list(1..7)

    for id <- rejeitados, do: assert(Task.await(clientes[id], 1_000) == :lotado)
    for id <- [primeiro | fila], do: assert(Task.yield(clientes[id], 0) == nil)
    refute_received {:evento, {:inicio_corte, _, _}}

    send(barbeiro, {:concluir, primeiro})
    assert_receive {:evento, {:fim_corte, ^primeiro}}

    for {id, ocupacao} <- Enum.zip(fila, [2, 1, 0]) do
      assert_receive {:evento, {:inicio_corte, ^id, ^ocupacao}}
      assert_receive {:cortando, ^barbeiro, ^id}
      refute_received {:evento, {:inicio_corte, _, _}}
      send(barbeiro, {:concluir, id})
      assert_receive {:evento, {:fim_corte, ^id}}
    end

    for id <- [primeiro | fila], do: assert(Task.await(clientes[id], 1_000) == :atendido)
    assert_receive {:evento, {:dormindo, ^barbeiro}}
    GenServer.stop(loja)
  end

  test "sem cadeiras de espera ainda é possível atender na cadeira de corte" do
    {loja, barbeiro} = barbearia_controlada(0)
    primeiro = Task.async(fn -> Barbeiro.chegar(loja, 1) end)
    assert_receive {:cortando, ^barbeiro, 1}
    assert Barbeiro.chegar(loja, 2) == :lotado
    send(barbeiro, {:concluir, 1})
    assert Task.await(primeiro, 1_000) == :atendido
    GenServer.stop(loja)
  end

  test "parada antecipada durante o corte encerra o barbeiro e libera a chamada pendente" do
    {loja, barbeiro} = barbearia_controlada(1)
    monitor = Process.monitor(barbeiro)

    cliente =
      Task.async(fn ->
        catch_exit(Barbeiro.chegar(loja, 1))
      end)

    assert_receive {:cortando, ^barbeiro, 1}
    assert :ok = GenServer.stop(loja)
    assert_receive {:DOWN, ^monitor, :process, ^barbeiro, :shutdown}
    assert {:normal, _chamada} = Task.await(cliente, 1_000)
  end

  defp barbearia_controlada(cadeiras) do
    teste = self()

    corte = fn id ->
      send(teste, {:cortando, self(), id})

      receive do
        {:concluir, ^id} -> :ok
      end
    end

    {:ok, loja} = Barbeiro.iniciar(cadeiras, corte, ApoioTeste.registro(teste))
    assert_receive {:evento, {:dormindo, barbeiro}}
    {loja, barbeiro}
  end
end
