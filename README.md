# Simulando um Ataque de Força Bruta com Medusa e Kali Linux

Documentação do laboratório prático de ataques de força bruta usando o **Kali Linux** e a ferramenta **Medusa** contra ambientes propositalmente vulneráveis (**Metasploitable 2** e **DVWA**), feito dentro de uma rede isolada em máquinas virtuais.

O objetivo aqui não é "invadir" nada, e sim entender como esse tipo de ataque funciona na prática pra conseguir defender melhor. Todo o trabalho foi feito num laboratório fechado, em VMs próprias, sem nenhum alvo real.

Desafio do **Bootcamp Santander Cibersegurança do Zero à Prática** (DIO).

---

## Aviso legal e ético

Testar força bruta em sistemas sem autorização é crime no Brasil (Lei 12.737/2012, a "Lei Carolina Dieckmann", e também a LGPD quando envolve dados pessoais).

Tudo que está aqui foi executado em:

- Máquinas virtuais que eu mesmo configurei
- Numa rede interna (host-only), sem saída pra internet
- Em alvos feitos de propósito pra treino (Metasploitable 2 e DVWA)

A ideia de documentar o ataque é justamente aprender a reconhecer e bloquear esse tipo de tentativa. As defesas estão descritas na seção [Medidas de mitigação](#medidas-de-mitigação).

---

## Sumário

- [O que é um ataque de força bruta](#o-que-é-um-ataque-de-força-bruta)
- [Tipos de ataque abordados](#tipos-de-ataque-abordados)
- [Ferramentas](#ferramentas)
- [Montando o ambiente](#montando-o-ambiente)
- [Reconhecimento com Nmap](#reconhecimento-com-nmap)
- [Criando as wordlists](#criando-as-wordlists)
- [Cenário 1: força bruta em FTP](#cenário-1-força-bruta-em-ftp)
- [Cenário 2: força bruta em formulário web (DVWA)](#cenário-2-força-bruta-em-formulário-web-dvwa)
- [Cenário 3: password spraying em SMB](#cenário-3-password-spraying-em-smb)
- [Validando o acesso](#validando-o-acesso)
- [Medidas de mitigação](#medidas-de-mitigação)
- [Limitações do Medusa e dicas](#limitações-do-medusa-e-dicas)
- [O que aprendi](#o-que-aprendi)
- [Referências](#referências)

---

## O que é um ataque de força bruta

Força bruta é uma tentativa de descobrir uma credencial testando várias combinações até acertar. Não existe "mágica", é teste e repetição automatizados. O que muda é a estratégia:

- **Força bruta pura:** testa todas as combinações possíveis de caracteres. Funciona em teoria pra qualquer senha, mas na prática é inviável contra senhas longas pelo tempo que leva.
- **Ataque de dicionário:** em vez de testar tudo, usa uma lista pronta de senhas prováveis (as famosas wordlists). É muito mais rápido e pega a maioria das senhas fracas.

O ponto fraco que esses ataques exploram quase nunca é a criptografia. É o comportamento humano: senha curta, senha óbvia, senha repetida em vários serviços e login sem bloqueio depois de várias tentativas erradas.

## Tipos de ataque abordados

Durante o lab apareceram quatro abordagens que vale separar bem:

| Abordagem | Como funciona | Quando é usada |
|-----------|---------------|----------------|
| Dicionário | Muitas senhas contra **um** usuário | Quando se conhece o usuário e se aposta numa senha fraca |
| Password spraying | **Uma** senha comum contra **muitos** usuários | Pra fugir do bloqueio por tentativas, espalhando o teste |
| Credential stuffing | Pares usuário+senha vazados em outros sites | Explora reuso de senha entre serviços |
| Enumeração | Descobrir quais usuários existem antes de atacar | Fase de reconhecimento, reduz o esforço do ataque |

O password spraying é esperto por um motivo: a maioria dos sistemas bloqueia a conta depois de X erros seguidos. Testando só uma senha por usuário, o atacante raramente estoura esse limite e passa despercebido.

## Ferramentas

A estrela do lab é o **Medusa**, mas ele não trabalha sozinho. Resumo do que foi usado:

- **Medusa:** brute forcer paralelo, rápido e modular. Suporta vários protocolos (FTP, SSH, HTTP, SMB, MySQL e outros) através de módulos.
- **Nmap:** mapeamento de portas e serviços, pra saber o que atacar antes de atacar.
- **smbclient / enum4linux:** enumeração de compartilhamentos e usuários em SMB.
- **Hydra, Ncrack, Patator, John, WPScan:** outras ferramentas de brute force / quebra de hash vistas no bootcamp. Cada uma tem um nicho (o John quebra hashes offline, o WPScan foca em WordPress etc.), mas a lógica é a mesma.

O Medusa já vem instalado no Kali. Pra conferir a versão e os módulos disponíveis:

```bash
medusa -V
medusa -d
```

## Montando o ambiente

A base de tudo é separar bem o ambiente pra nada escapar pra rede de verdade. Usei o **VirtualBox** com duas VMs:

| VM | Papel | IP (host-only) |
|----|-------|----------------|
| Kali Linux | Máquina do atacante | 192.168.56.10 |
| Metasploitable 2 | Alvo vulnerável | 192.168.56.101 |

Pontos importantes da configuração:

1. As duas VMs ficam num adaptador **Host-Only** (rede interna do VirtualBox). Assim elas se enxergam entre si, mas não têm rota pra internet.
2. O Metasploitable 2 é uma distro Linux cheia de serviços inseguros de propósito (FTP, SMB, MySQL, etc.). Usuário e senha padrão são `msfadmin` / `msfadmin`.
3. O **DVWA** (Damn Vulnerable Web Application) foi usado pro cenário web. Ele já vem no Metasploitable, acessível pelo navegador em `http://192.168.56.101/dvwa`.

Pra confirmar que a rede está fechada e que o alvo responde:

```bash
# do kali, pingando o alvo
ping -c 2 192.168.56.101

# conferindo que nao ha rota pra internet nessa interface
ip route
```

## Reconhecimento com Nmap

Antes de qualquer ataque vem o reconhecimento. Não dá pra atacar um serviço sem saber se ele existe e em qual porta. O Nmap resolve isso:

```bash
# varredura de portas e deteccao de versao dos servicos
nmap -sV -p- 192.168.56.101 -oN recon-alvo.txt
```

O que interessa pro lab no resultado:

```
21/tcp    open  ftp         vsftpd 2.3.4
22/tcp    open  ssh         OpenSSH 4.7p1
139/tcp   open  netbios-ssn Samba smbd 3.X
445/tcp   open  netbios-ssn Samba smbd 3.X
80/tcp    open  http        Apache httpd 2.2.8
```

Com isso já dá pra planejar: FTP na 21, SMB na 139/445 e o servidor web na 80. São os três cenários que vêm a seguir.

## Criando as wordlists

Wordlist é o combustível do ataque de dicionário. Dá pra usar as que já vêm no Kali (a `rockyou.txt` é a mais famosa, fica em `/usr/share/wordlists/`), mas pro lab criei listas pequenas e direcionadas, que é o mais realista num teste focado.

Arquivo de **usuários** (`wordlists/usuarios.txt`):

```
root
admin
msfadmin
user
service
```

Arquivo de **senhas comuns** (`wordlists/senhas-comuns.txt`):

```
123456
password
admin
msfadmin
root
senha123
```

Dica que aprendi: lista enxuta e bem pensada bate lista gigante e genérica na maioria dos casos. O atacante que conhece o contexto (nome da empresa, ano, padrão de senha) monta listas muito mais eficientes. Ferramentas como o **Crunch** e o **Cewl** ajudam a gerar wordlists personalizadas.

## Cenário 1: força bruta em FTP

O FTP do Metasploitable (vsftpd) aceita autenticação por usuário e senha, sem bloqueio por tentativas. Alvo fácil pra ilustrar o conceito.

Comando usado:

```bash
medusa -h 192.168.56.101 -U wordlists/usuarios.txt -P wordlists/senhas-comuns.txt -M ftp -t 4
```

O que cada parte faz:

| Parâmetro | Função |
|-----------|--------|
| `-h` | host alvo (um IP só; `-H` pra lista de hosts) |
| `-U` | arquivo com a lista de usuários |
| `-P` | arquivo com a lista de senhas |
| `-M ftp` | módulo do protocolo FTP |
| `-t 4` | número de testes em paralelo (threads) |

Quando o Medusa acerta uma combinação, ele marca com `SUCCESS`:

```
ACCOUNT FOUND: [ftp] Host: 192.168.56.101 User: msfadmin Password: msfadmin [SUCCESS]
```

A lição aqui é direta: serviço sem limite de tentativas + senha padrão nunca trocada = acesso em segundos.

## Cenário 2: força bruta em formulário web (DVWA)

Formulário web é diferente de um serviço como FTP. O Medusa precisa do módulo HTTP e de saber como o formulário funciona: qual o método (GET/POST), quais os campos e como o site sinaliza que o login falhou.

No DVWA (nível de segurança *low*), o login é via GET e a mensagem de erro é "Login failed". O ataque fica assim:

```bash
medusa -h 192.168.56.101 -U wordlists/usuarios.txt -P wordlists/senhas-comuns.txt \
  -M web-form \
  -m FORM:"/dvwa/vulnerabilities/brute/index.php" \
  -m FORM-DATA:"username=^USER^&password=^PASS^&Login=Login" \
  -m DENY-SIGNAL:"Login failed"
```

Os marcadores `^USER^` e `^PASS^` são onde o Medusa injeta cada combinação da wordlist. O `DENY-SIGNAL` é o texto que aparece quando o login dá errado. Se a resposta não tiver esse texto, o Medusa entende que acertou.

Detalhe que vale anotar: formulários web costumam usar token anti-CSRF e cookie de sessão. No DVWA *low* isso é frouxo, mas em níveis mais altos (e em apps reais) o token muda a cada requisição, o que quebra o ataque simples e é uma das defesas mais eficazes.

> As evidências em tela (prints dos comandos e dos resultados) ficam na pasta [`/images`](./images).

## Cenário 3: password spraying em SMB

Esse foi o cenário mais interessante, porque junta duas fases: primeiro **enumerar** os usuários, depois **espalhar** uma senha comum entre eles.

### Fase 1: enumeração

Antes de testar senha, descobrir quem existe. O `enum4linux` puxa a lista de usuários do SMB mal configurado:

```bash
enum4linux -U 192.168.56.101
```

Os usuários encontrados vão pra um arquivo (`wordlists/usuarios-smb.txt`), que vira a entrada da próxima fase.

### Fase 2: o spraying

Em vez de testar muitas senhas por usuário (que dispararia bloqueio num sistema bem configurado), testo **uma** senha comum contra **todos** os usuários:

```bash
medusa -h 192.168.56.101 -U wordlists/usuarios-smb.txt -p "senha123" -M smbnt
```

Repare no `-p` minúsculo: é uma senha única, não uma lista. Essa é a assinatura do password spraying. Num ambiente corporativo mal configurado, onde várias contas usam a mesma senha padrão, isso derruba o acesso de um monte de gente de uma vez só.

## Validando o acesso

Achar a credencial é metade do trabalho. A outra metade é provar que ela funciona de verdade. Pro SMB usei o `smbclient` pra listar os compartilhamentos e entrar com a credencial descoberta:

```bash
# lista os compartilhamentos disponiveis
smbclient -L //192.168.56.101 -U msfadmin

# conecta num compartilhamento usando a credencial encontrada
smbclient //192.168.56.101/tmp -U msfadmin
```

Entrando no prompt `smb: \>`, dá pra listar e baixar arquivos, o que confirma que o acesso é real e não um falso positivo da ferramenta.

## Medidas de mitigação

Essa é a parte que de fato importa. Documentar o ataque só faz sentido se virar defesa. O que bloqueia ou atrapalha cada um dos cenários acima:

**Contra força bruta em geral**

- **Política de senha forte:** senhas longas, com mistura de caracteres, sem padrão óbvio. Mata o ataque de dicionário.
- **Bloqueio por tentativas (account lockout):** travar a conta ou aumentar o tempo de espera depois de X erros. Torna a força bruta pura inviável.
- **Rate limiting e CAPTCHA:** limitar requisições por IP e exigir verificação humana no login web.
- **MFA (autenticação em dois fatores):** mesmo com a senha certa, o atacante não entra sem o segundo fator. É a defesa mais efetiva.

**Contra password spraying**

- Monitorar tentativas de login falhas **espalhadas entre várias contas**, não só por conta. O spraying some do radar quando você olha conta por conta, mas aparece quando olha o todo.
- Proibir senhas comuns e senhas iguais entre contas.

**Contra enumeração de usuários**

- Não deixar o SMB expor a lista de usuários pra sessões anônimas.
- Mensagens de erro genéricas no login ("usuário ou senha inválidos", nunca "usuário não existe"), pra não entregar quais contas são válidas.

**No geral**

- Desligar serviços que não são usados (o FTP do lab não precisava existir).
- Manter tudo atualizado (o vsftpd 2.3.4 do alvo é cheio de falhas conhecidas).
- Centralizar e revisar os logs de autenticação.

## Limitações do Medusa e dicas

Da aula extra sobre o Medusa, o que ficou:

- **Barulho:** força bruta gera muito tráfego e enche o log de falhas. Num ambiente monitorado, é fácil de detectar. Ou seja, contra um sistema bem configurado o ataque quase sempre é percebido.
- **Depende da wordlist:** sem a senha na lista, o Medusa não acha nada. Qualidade da lista importa mais que o tamanho.
- **Threads com equilíbrio:** subir muito o `-t` acelera, mas pode derrubar o serviço ou travar a conexão. Melhor achar o ponto de equilíbrio do que ir no máximo.
- **Nem todo módulo é igual:** o módulo web (`web-form`) exige configurar certo os campos e o sinal de erro. Um detalhe errado e o ataque não funciona, mesmo com a senha certa na lista.
- **Travas reais quebram o ataque:** lockout, MFA e tokens anti-CSRF param o Medusa. Ou seja, as mesmas defesas da seção anterior são exatamente o que limita a ferramenta.

## O que aprendi

Fazer o lab deixou algumas coisas bem mais claras do que só ler sobre:

1. Força bruta não ataca a tecnologia, ataca a senha fraca e a configuração preguiçosa. O problema quase nunca é o algoritmo, é o padrão deixado no sistema.
2. Reconhecimento vem antes do ataque. Sem o Nmap e a enumeração, o ataque é um tiro no escuro.
3. Password spraying mostra por que "bloqueio por conta" não basta. Tem que olhar o comportamento no conjunto.
4. Entender o ataque é o caminho pra defesa. Cada comando que rodei tem uma defesa direta do outro lado, e foi isso que mais me marcou no desafio.

## Referências

- [Kali Linux — Site Oficial](https://www.kali.org/)
- [Medusa — Documentação](https://github.com/jmk-foofus/medusa)
- [DVWA — Damn Vulnerable Web Application](https://github.com/digininja/DVWA)
- [Nmap — Manual Oficial](https://nmap.org/book/man.html)
- [Metasploitable 2 — Documentação](https://docs.rapid7.com/metasploit/metasploitable-2/)
- [OWASP — Brute Force Attack](https://owasp.org/www-community/attacks/Brute_force_attack)

---

Projeto feito por **Rafael Abreu** como entrega do desafio de laboratório da DIO.
