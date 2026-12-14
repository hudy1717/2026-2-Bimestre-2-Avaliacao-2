defmodule LeitorEscritorTest do
  use ExUnit.Case, async: true
  alias LeitorEscritor, as: Recurso

  test "leitores compartilham acesso, escritor espera sua vez e novo leitor respeita a fila" do
    {:ok, recurso} = Recurso.iniciar(10, ApoioTeste.registro(self()))
    monitor = Process.monitor(recurso)
    assert Recurso.solicitar(recurso, :leitura, 1) == {:ok, 10}
    assert Recurso.solicitar(recurso, :escrita, 9) == {:erro, :acesso_ja_concedido}
    segundo = participante(recurso, :leitura, 2)
    assert_receive {:evento, {:inicio_leitura, 2, 10, 2}}

    escritor = participante(recurso, :escrita, 1)
    assert_receive {:evento, {:pedido, :escrita, 1}}
    terceiro = participante(recurso, :leitura, 3)
    assert_receive {:evento, {:pedido, :leitura, 3}}
    proximo_escritor = participante(recurso, :escrita, 2)
    assert_receive {:evento, {:pedido, :escrita, 2}}

    assert Recurso.concluir_escrita(recurso, 99) == {:erro, :sem_escrita}
    assert :ok = Recurso.concluir_leitura(recurso)
    refute_received {:evento, {:inicio_escrita, _, _}}
    refute_received {:evento, {:inicio_leitura, 3, _, _}}
    send(segundo.pid, :concluir)
    assert Task.await(segundo, 1_000) == :ok
    assert_receive {:evento, {:inicio_escrita, 1, 10}}
    refute_received {:evento, {:inicio_escrita, 2, _}}
    refute_received {:evento, {:inicio_leitura, 3, _, _}}

    send(escritor.pid, :concluir)
    assert Task.await(escritor, 1_000) == :ok
    assert_receive {:evento, {:fim_escrita, 1, 11}}
    assert_receive {:evento, {:inicio_leitura, 3, 11, 1}}
    refute_received {:evento, {:inicio_escrita, 2, _}}
    send(terceiro.pid, :concluir)
    assert Task.await(terceiro, 1_000) == :ok
    assert_receive {:evento, {:inicio_escrita, 2, 11}}
    send(proximo_escritor.pid, :concluir)
    assert Task.await(proximo_escritor, 1_000) == :ok
    assert_receive {:evento, {:fim_escrita, 2, 12}}
    assert :ok = GenServer.stop(recurso)
    assert_receive {:DOWN, ^monitor, :process, ^recurso, :normal}
  end

  test "múltiplos escritores somam sem perder atualizações e leitores têm visão consistente" do
    resultado =
      Recurso.executar(
        leitores: 4,
        escritores: 3,
        operacoes: 10,
        durante_acesso: fn -> :ok end
      )

    assert resultado.valor_final == 30
    assert length(resultado.leituras) == 4

    for leituras <- resultado.leituras do
      assert length(leituras) == 10
      assert Enum.sort(leituras) == leituras
      assert Enum.all?(leituras, &(&1 in 0..30))
    end
  end

  defp participante(recurso, tipo, id) do
    Task.async(fn ->
      {:ok, valor} = Recurso.solicitar(recurso, tipo, id)

      receive do
        :concluir when tipo == :leitura -> Recurso.concluir_leitura(recurso)
        :concluir -> Recurso.concluir_escrita(recurso, valor + 1)
      end
    end)
  end
end
