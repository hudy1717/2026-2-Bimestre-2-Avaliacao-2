ExUnit.start(timeout: 5_000, assert_receive_timeout: 1_000)

defmodule ApoioTeste do
  def registro(destino) do
    fn evento, _mensagem -> send(destino, {:evento, evento}) end
  end

  def eventos do
    receive do
      {:evento, evento} -> [evento | eventos()]
    after
      0 -> []
    end
  end
end
