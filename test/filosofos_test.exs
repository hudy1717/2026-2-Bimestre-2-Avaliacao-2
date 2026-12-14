defmodule FilosofosTest do
  use ExUnit.Case, async: true

  test "só o dono libera o par e o primeiro pedido bloqueado mantém sua posição" do
    {:ok, mesa} = Filosofos.iniciar(4, ApoioTeste.registro(self()))
    monitor = Process.monitor(mesa)
    assert Filosofos.pedir_garfos(mesa, 0) == {:erro, :filosofo_invalido}
    assert Filosofos.pedir_garfos(mesa, 1) == {:ok, [1, 2]}
    assert Filosofos.pedir_garfos(mesa, 1) == {:erro, :ja_possui_garfos}

    intruso = Task.async(fn -> Filosofos.liberar_garfos(mesa) end)
    assert Task.await(intruso, 1_000) == {:erro, :sem_garfos}
    segundo = filosofo_controlado(mesa, 2)
    assert_receive {:evento, {:pedido, 2}}
    terceiro = filosofo_controlado(mesa, 3)
    assert_receive {:evento, {:pedido, 3}}
    refute_received {:evento, {:comendo, 2, _}}
    refute_received {:evento, {:comendo, 3, _}}

    assert :ok = Filosofos.liberar_garfos(mesa)
    assert_receive {:evento, {:comendo, 2, [2, 3]}}
    refute_received {:evento, {:comendo, 3, _}}
    send(segundo.pid, :liberar)
    assert_receive {:evento, {:comendo, 3, [3, 4]}}
    send(terceiro.pid, :liberar)
    assert Task.await_many([segundo, terceiro], 1_000) == [:ok, :ok]

    assert :ok = GenServer.stop(mesa)
    assert_receive {:DOWN, ^monitor, :process, ^mesa, :normal}
  end

  test "dois filósofos com pares disjuntos comem ao mesmo tempo" do
    {:ok, mesa} = Filosofos.iniciar(4, ApoioTeste.registro(self()))
    assert Filosofos.pedir_garfos(mesa, 1) == {:ok, [1, 2]}
    terceiro = filosofo_controlado(mesa, 3)
    assert_receive {:evento, {:comendo, 3, [3, 4]}}
    assert :ok = Filosofos.liberar_garfos(mesa)
    send(terceiro.pid, :liberar)
    assert Task.await(terceiro, 1_000) == :ok
    GenServer.stop(mesa)
  end

  test "todos concluem as refeições em mesas de tamanhos diferentes sem sobrepor garfos" do
    for {pessoas, refeicoes} <- [{5, 3}, {2, 2}, {6, 4}, {3, 0}] do
      assert Filosofos.executar(
               filosofos: pessoas,
               refeicoes: refeicoes,
               registro: ApoioTeste.registro(self()),
               pensar: fn -> :ok end,
               comer: fn -> :ok end
             ) == Map.new(1..pessoas, &{&1, refeicoes})

      eventos = ApoioTeste.eventos()
      conclusoes = for {:refeicao, id, numero} <- eventos, do: {id, numero}
      esperadas = for id <- 1..pessoas, numero <- 1..refeicoes//1, do: {id, numero}
      assert Enum.sort(conclusoes) == esperadas

      garfos_em_uso =
        Enum.reduce(eventos, %{}, fn
          {:comendo, id, [esquerdo, direito]}, ativos ->
            assert esquerdo == id
            assert direito == rem(id, pessoas) + 1
            refute Map.has_key?(ativos, esquerdo)
            refute Map.has_key?(ativos, direito)
            ativos |> Map.put(esquerdo, id) |> Map.put(direito, id)

          {:liberados, id, [esquerdo, direito]}, ativos ->
            assert ativos[esquerdo] == id
            assert ativos[direito] == id
            Map.drop(ativos, [esquerdo, direito])

          _, ativos ->
            ativos
        end)

      assert garfos_em_uso == %{}
    end
  end

  defp filosofo_controlado(mesa, id) do
    Task.async(fn ->
      {:ok, _} = Filosofos.pedir_garfos(mesa, id)

      receive do
        :liberar -> Filosofos.liberar_garfos(mesa)
      end
    end)
  end
end
