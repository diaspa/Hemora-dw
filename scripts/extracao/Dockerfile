# Imagem do programa de extração (fontes -> bronze).
# Parte de uma imagem oficial com Python e acrescenta só as bibliotecas de ligação às bases.

FROM python:3.13-slim

# Pasta de trabalho dentro do contentor.
WORKDIR /app

# Primeiro só o requirements.txt: assim o Docker reaproveita esta camada
# e não volta a instalar as bibliotecas sempre que o código muda.
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Depois o código.
COPY . .

# O que o contentor corre quando arranca.
CMD ["python", "extrair.py"]
