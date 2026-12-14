defmodule Registro do
  @moduledoc false

  def emitir(nil, _evento, _mensagem), do: :ok
  def emitir(registro, evento, mensagem), do: registro.(evento, mensagem)
end
