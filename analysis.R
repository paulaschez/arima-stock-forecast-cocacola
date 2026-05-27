# 0. LIBRARIES / LIBRERÍAS

library(forecast)
library(tseries)
library(lubridate)
library(dplyr)
library(ggplot2)

dir.create("output", showWarnings = FALSE)

# Configuración de tema para gráficos más bonitos
theme_set(theme_minimal())

#  1. DATA LOADING & PREPARATION / CARGA Y PREPARACIÓN
cat(" \nSTEP 1: DATA LOADING & PREPARATION \n")
cat("================================================\n")

# Carga de datos
raw_data <- read.csv("data/KO_1919-09-05_2025-09-14.csv")

# Inspección inicial
cat("Original dataset dimensions:", dim(raw_data), "\n")

# Limpieza: La primera fila suele contener metadatos erróneos en estos datasets
# Eliminamos la fila 1 y reseteamos el dataset
clean_data <- raw_data[-1, ]

# Verificación de nulos
null_check <- any(is.na(clean_data))
cat("Null values detected:", null_check, "\n")

# Transformación de tipos de datos
# Convertimos todas las columnas numéricas y la fecha
clean_data <- clean_data |>
  mutate(date = as.Date(date)) |>
  mutate(across(c(open, high, low, close, adj_close, volume), as.numeric))

# ESTRATEGIA DE AGREGACIÓN (CRUCIAL PARA LA RÚBRICA):
# El mercado cierra los fines de semana. Para evitar huecos (NA) y suavizar
# la volatilidad diaria, calculamos el precio promedio OHLC y agrupamos por MES.

monthly_data <- clean_data |>
  # 1. Calcular precio promedio diario (open, high, low, close)
  mutate(daily_price = (open + high + low + close) / 4) |>

  # 2. Agrupar por mes
  mutate(month_date = floor_date(date, "month")) |>
  group_by(month_date) |>

  # 3. Calcular el precio final mensual
  summarise(monthly_price = mean(daily_price, na.rm = TRUE))

cat("Data aggregated successfully. Monthly records:", nrow(monthly_data), "\n")

# Creación del objeto Time Series (ts)
# Detectamos automáticamente el año y mes de inicio
start_year <- year(min(monthly_data$month_date))
start_month <- month(min(monthly_data$month_date))

ts_coke <- ts(monthly_data$monthly_price,
              start = c(start_year, start_month),
              frequency = 12)

# Visualización inicial
autoplot(ts_coke, col = "steelblue") +
  ggtitle("Coca-Cola Monthly Stock Price (OHLC Average)") +
  xlab("Year") + ylab("Price ($)")

ggsave(
  "output/1_coca_cola_historical.png",
  width = 10, height = 6, bg = "white"
)

#  2. EDA: DECOMPOSITION / DESCOMPOSICIÓN
# ---------------------------------------
cat(" \nSTEP 2: DECOMPOSITION \n")
cat("=========================\n")

# Descomposición aditiva para ver Tendencia, Estacionalidad y Ruido
components_ts <- decompose(ts_coke)
png(
  "output/2_time_series_decomposition.png",
  width = 800, height = 600, bg = "white"
)
plot(components_ts)
dev.off()


#  3. STATIONARITY ANALYSIS / ANÁLISIS DE ESTACIONARIEDAD
# -------------------------------------------------------
cat("\nSTEP 3: STATIONARITY ANALYSIS (ADF TEST) \n")
cat("==========================================\n")

# 1. Transformación Logarítmica
# Para estabilizar la varianza
ts_log <- log(ts_coke)

# 2. Diferenciación
# Para eliminar la tendencia (hacer la media constante)
recommended_d <- ndiffs(ts_log)
cat("Number of differences needed according to ndiffs():", recommended_d, "\n")
ts_stationary <- diff(ts_log, differences = recommended_d)

# Visualización de la serie estacionaria
autoplot(ts_stationary, col = "blue") +
  ggtitle("Transformed Series (Log + Diff) - Stationary") +
  xlab("Year") + ylab("Log Returns") +
  theme_bw()

ggsave("output/3_stationary_series.png", width = 10, height = 6, bg = "white")

# 3. Test Estadístico (Augmented Dickey-Fuller / ADF)
# H0 (Hipótesis nula): La serie no es estacionaria.
# H1 (Hipótesis alternativa): La serie es estacionaria.
# Queremos que el valor de p sea < 0.05
adf_result <- adf.test(ts_stationary)
print(adf_result)

if (adf_result$p.value < 0.05) {
  cat(
    "RESULT: The series is STATIONARY (p-value < 0.05). Proceed to modeling.\n"
  )
} else {
  cat("RESULT: The series is NOT stationary. More differentiation needed.\n")
}


#  4. MODELING / MODELADO
# -----------------------
cat("\nSTEP 4: ARIMA MODELING (AUTO VS MANUAL) \n")
cat("========================================\n")

#  ENFOQUE 1: AUTOMÁTICO
# Se utiliza trace=FALSE para limpiar la salida,
# seasonal=TRUE (por defecto) para detectar patrones
auto_model <- auto.arima(ts_log, seasonal = TRUE, trace = FALSE)
cat("Auto Arima chose:\n")
print(summary(auto_model))

#  ENFOQUE 2: MANUAL
# Análisis visual de correlogramas para justificar p, d, q
acf(ts_stationary, lag.max = 140)
pacf(ts_stationary, lag.max = 140)

# Basado en los gráficos y el auto.arima, definimos el modelo manual.
# ACF corta en 1 -> q=1 (MA)
# PACF decae -> p=0 (AR)
# Estacionalidad detectada en lag 12 -> P=1
manual_model <- Arima(ts_log, order = c(0, 1, 1),
                      seasonal = c(1, 0, 0),
                      include.drift = TRUE)

# Análisis de significancia
# Verificamos si los coeficientes son significativos (intervalo no incluye el 0)
cat("\nCoefficient Significance (Confidence Intervals)\n")
intervals <- confint(manual_model)
print(intervals)
cat("Interpretation: If interval does NOT cross 0,
the coefficient is significant.\n")

# Comparativa de AIC /BIC
cat("\n Model Comparison (AIC & BIC)\n")
metrics <- data.frame(
  Model = c("Auto ARIMA", "Manual ARIMA"),
  AIC = c(auto_model$aic, manual_model$aic),
  BIC = c(auto_model$bic, manual_model$bic)
)
print(metrics)
cat("Selection Criteria: Lower values are better.\n")

#  5. VALIDATION / VALIDACIÓN
# ---------------------------
cat(" \nSTEP 5: RESIDUAL VALIDATION \n")
cat("================================================\n")

# Análisis gráfico de residuos
checkresiduals(manual_model)

# Test Ljung-Box para confirmar "Ruido Blanco"
# H0: Residuos independientes. (Buscamos p-value > 0.05)
lb_test <- checkresiduals(manual_model, plot = FALSE)

if (lb_test$p.value > 0.05) {
  cat("\nVALIDATION SUCCESS: Residuals are White Noise (p-value > 0.05).\n")
} else {
  cat("\nVALIDATION WARNING: Residuals show autocorrelation.\n")
}


# 6. FORECASTING / PREDICCIÓN
# ----------------------------
cat(" \nSTEP 6: FUTURE FORECASTING \n")
cat("================================================\n")

# Proyección a 24 meses (2 años)
forecast_values <- forecast(manual_model, h = 24, level = c(80, 95))

# Gráfico con intervalos de confianza
autoplot(forecast_values) +
  ggtitle("Coca-Cola Price Forecast 2025-2027 (Log Scale)") +
  xlab("Year") + ylab("Log(Price)") +
  theme_minimal() +
  theme(plot.title = element_text(face = "bold", size = 14))

ggsave("output/4_coca_cola_forecast.png", width = 10, height = 6, bg = "white")


# Mostramos los valores numéricos del pronóstico (escala logarítmica)
cat("Forecasted Values (Log Scale)\n")
print(forecast_values)

# CONVERSIÓN A DÓLARES REALES
# Como el modelo predice logs,
# aplicamos la exponencial para tener precios reales
real_price_forecast <- exp(forecast_values$mean)

cat("\n BUSINESS INSIGHTS: ESTIMATED PRICES ($) \n")
print(tail(real_price_forecast))
cat("--\n")
