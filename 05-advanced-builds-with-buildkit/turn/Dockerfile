FROM python:3.13-slim
WORKDIR /srv
COPY password.txt .
COPY requirements.txt .
RUN pip install -r requirements.txt
RUN rm password.txt
