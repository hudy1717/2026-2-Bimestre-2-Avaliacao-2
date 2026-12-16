# Atividade 2.2 - Problema clássicos de concorrência

## Informações gerais

- **Público-alvo**: estudantes da disciplina de **Sistemas Operacionais** do curso de [TADS](https://diatinf.ifrn.edu.br/cursos/tecnologia-em-analise-e-desenvolvimento-de-sistemas/) na [DIATINF](https://diatinf.ifrn.edu.br/).
- **Professor**: [L. A. Minora](https://github.com/leonardo-minora/).
- **Objetivo geral**: implementar solução em tecnologias diferentes os problemas clássicos de concorrência (jantar dos filósofos, produtor e consumidor, leitor e escritor, bardeiro)

---
## Exemplo em python

### jantar dos filósofos

### produtor e consumidor

### leitor e escritor

### bardeiro
Que ótimo que você está explorando isso! Mesmo sendo novato em programação, acompanhar o **Problema do Barbeiro Dorminhoco** em Python é uma excelente forma de visualizar como várias tarefas (`threads`) acontecem ao mesmo tempo sem bagunçar os dados.

Em Python, usamos o módulo `threading` para criar *threads* (tarefas que rodam concorrentemente) e as classes `Lock` (nosso *mutex*) e `Semaphore` (nosso semáforo).

#### Código Completo em Python

```python
import random
import threading
import time

# Capacidade máxima de cadeiras na sala de espera (a cadeira de corte é à parte)
N_CADEIRAS = 3
TOTAL_CLIENTES = 7

# Contador compartilhado de quantos clientes estão sentados na sala de espera
clientes_esperando = 0

# Mutex (Lock): garante que apenas uma thread mexa em 'clientes_esperando' por vez
mutex = threading.Lock()

# Semáforo 'clientes': começa em 0 (nenhum cliente esperando).
# O barbeiro faz .acquire() para dormir; o cliente faz .release() para avisar que há cliente.
sem_clientes = threading.Semaphore(0)

# Semáforo 'barbeiro': começa em 0 (barbeiro ainda não chamou ninguém).
# O cliente faz .acquire() para esperar ser chamado; o barbeiro faz .release() para chamar.
sem_barbeiro = threading.Semaphore(0)


def cliente(id_cliente):
    global clientes_esperando

    # 1. Entra na seção crítica para olhar a sala de espera com segurança
    with mutex:
        if clientes_esperando < N_CADEIRAS:
            clientes_esperando += 1
            print(f"[Cliente {id_cliente}] Sentou na espera. Esperando agora: {clientes_esperando}/{N_CADEIRAS}")
            # Avisa que há mais um cliente (e acorda o barbeiro se ele estiver dormindo)
            sem_clientes.release()
        else:
            print(f"[Cliente {id_cliente}] Sala cheia ({N_CADEIRAS}/{N_CADEIRAS}). Foi embora!")
            return

    # 2. Espera o barbeiro chamar para a cadeira de corte
    sem_barbeiro.acquire()

    # 3. Recebe o corte (fora do mutex para não travar outros clientes)
    print(f"[Cliente {id_cliente}] Está tendo o cabelo cortado...")
    time.sleep(random.uniform(1.0, 2.0))
    print(f"[Cliente {id_cliente}] Corte finalizado e saiu da barbearia.")


def barbeiro():
    global clientes_esperando

    while True:
        # 1. Dorme se não houver clientes esperando (sem_clientes == 0)
        sem_clientes.acquire()

        # 2. Atualiza o contador da sala de espera com exclusão mútua
        with mutex:
            clientes_esperando -= 1
            print(f"[Barbeiro] Chamou 1 cliente. Vagas livres na espera: {N_CADEIRAS - clientes_esperando}/{N_CADEIRAS}")
            # Sinaliza ao cliente que ele pode ir para a cadeira de corte
            sem_barbeiro.release()

        # 3. Corta o cabelo (fora do mutex para não bloquear chegadas/saídas)
        print("[Barbeiro] Cortando cabelo...")
        time.sleep(random.uniform(1.2, 2.2))
        print("[Barbeiro] Terminou um corte.")


# Cria e inicia a thread do barbeiro (daemon=True encerra junto com o programa principal)
thread_barbeiro = threading.Thread(target=barbeiro, daemon=True)
thread_barbeiro.start()

# Simula clientes chegando em intervalos variados
threads_clientes = []
for i in range(1, TOTAL_CLIENTES + 1):
    t = threading.Thread(target=cliente, args=(i,))
    threads_clientes.append(t)
    t.start()
    time.sleep(random.uniform(0.2, 0.8))

# Espera todos os clientes terminarem seu fluxo
for t in threads_clientes:
    t.join()

time.sleep(2.5)
print("Simulação encerrada.")

```

#### Explicação Passo a Passo (Para Quem Está Começando)

Se você ainda não tem intimidade com programação concorrente, foque nestes quatro pontos:

* **O que é uma `Thread`?** Pense nela como um "ajudante" executando uma função em paralelo. Aqui, temos **1 thread para o barbeiro** e **várias threads para os clientes** chegando ao mesmo tempo.
* **Por que usar `with mutex:`?** A variável `clientes_esperando` é compartilhada entre várias threads. O `with mutex:` funciona como uma chave de porta: só uma thread entra por vez para ler ou alterar o número de cadeiras, evitando que duas threads contem errado ao mesmo tempo.
* **O que fazem `.acquire()` e `.release()` nos semáforos?**
* `.acquire()` ("adquirir"): se o contador do semáforo for maior que `0`, ele diminui `1` e segue; se for `0`, **a thread pausa (dorme)** até alguém fazer `.release()`.
* `.release()` ("liberar"): aumenta o contador do semáforo em `1` e **acorda** uma thread que esteja esperando nele, se houver.


* **Por que `time.sleep(...)` fica FORA do `with mutex:`?** O `time.sleep` simula o tempo de cortar cabelo. Se ficasse dentro do `mutex`, ninguém mais conseguiria nem verificar se há vaga na sala de espera enquanto o corte acontece.

#### Como Testar e Observar o Comportamento

1. Salve o código como `barbeiro.py` e rode no terminal com `python barbeiro.py`.
2. Como o tempo de chegada e de corte usa `random.uniform(...)`, cada execução gera uma ordem diferente.
3. Experimente mudar `N_CADEIRAS = 1` ou diminuir o `time.sleep` de chegada dos clientes para forçar a sala a lotar e ver clientes indo embora.

Qual parte desse código você gostaria de destrinchar primeiro — como funciona o `with mutex:`, a troca entre `sem_clientes` e `sem_barbeiro`, ou como o Python lida com *threads*?


---
## Equipes
