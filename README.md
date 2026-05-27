# Predicción Bursátil con Series Temporales (ARIMA): Caso Coca-Cola

Este repositorio contiene un análisis avanzado de series temporales aplicado a los mercados financieros. El proyecto modela y predice el valor histórico de las acciones de Coca-Cola (KO) utilizando un modelo estadístico multivariante SARIMA, integrando técnicas de estabilización de varianza, validación de residuos y traducción de modelos matemáticos a métricas de negocio.

El conjunto de datos recoge la evolución diaria de las acciones de Coca-Cola en bolsa durante más de un siglo.

📄 **[Leer la Memoria Técnica Completa (PDF)](./docs/Memoria_Tecnica.pdf)**

---

## Origen de los Datos

El conjunto de datos utilizado en este proyecto ha sido extraído de Kaggle y contiene el histórico de cotización diaria de la compañía Coca-Cola (KO), abarcando más de un siglo de métricas financieras (*Open, High, Low, Close, Volume*). 

Este volumen masivo de datos crudos es ideal para testear la robustez de modelos estadísticos frente a periodos de alta volatilidad, ciclos económicos y transformaciones tecnológicas.

🔗 **[Descargar dataset original: Coca-Cola Stock Data (Over 100 Years) en Kaggle](https://www.kaggle.com/datasets/muhammadatiflatif/coca-cola-stock-data-over-100-years-of-trading)**

---

## Ingeniería de Datos y Preprocesamiento

El análisis de datos bursátiles presenta retos estructurales como la alta volatilidad y los huecos temporales (cierres de mercado en fines de semana y festivos). Para garantizar la solidez del modelado (`analysis.R`), se implementó el siguiente pipeline (ETL):

1. **Agregación OHLC:** En lugar de utilizar únicamente el precio de cierre, se calculó el precio promedio diario equilibrando las métricas Open, High, Low y Close.

2. **Remuestreo Mensual**: Se agruparon los datos diarios en medias mensuales para eliminar el ruido a corto plazo y resolver los valores nulos estructurales de los mercados cerrados.

3. **Estacionariedad (Transformación y Diferenciación)**: 
    * Se aplicó una **transformación logarítmica** para mitigar la heterocedasticidad (varianza creciente a lo largo de las décadas).
    * Se aplicó una diferenciación ($d=1$) para estabilizar la media y eliminar la tendencia secular. La estacionariedad de la serie resultante fue estadísticamente confirmada mediante el test de **Dickey-Fuller Aumentado (ADF)**.

---

## Modelado SARIMA y Validación

Se contrastó la búsqueda hiperparamétrica automática (`auto.arima`) con la inspección visual clásica de los correlogramas (ACF y PACF), convergiendo en la arquitectura óptima: $ARIMA(0,1,1)(1,0,0)[12]$ con *drift*.

- **(0,1,1)**: Parte no estacional. Un grado de diferenciación y un componente de Media Móvil (MA) en el primer retardo.

- **(1,0,0)[12]**: Parte estacional. Un componente Autorregresivo (SAR) que captura los ciclos anuales (12 meses) de la compañía.

**Validación de Residuos**: Se verificó que el modelo extrajo toda la información subyacente. El test de **Ljung-Box** ($p > 0.05$) confirmó que los residuos se distribuyen de forma normal y actúan como "Ruido Blanco" (sin autocorrelación), certificando la validez de la predicción.

---

## Forecasting y Conclusiones de Negocio

El modelo generó una proyección estadística a 24 meses. Al revertir la escala logarítmica mediante la función exponencial, se extrajeron las siguientes conclusiones en dólares reales:

- **Estructura Robusta**: El modelo estima una continuación de la tendencia alcista, proyectando un valor medio cercano a los 79$ por acción para finales de 2027.

- **Inercia Histórica**: El análisis demuestra que el crecimiento es predecible y responde a una inercia histórica secular, no a fluctuaciones aleatorias.

- **Recomendación Estratégica**: El activo se perfila como una inversión de bajo riesgo, por lo que se recomienda una estrategia de "**Hold/Buy**" para carteras orientadas al largo plazo.

---

## Arquitectura del Proyecto

```text
arima-stock-forecast-cocacola/
├── data/                   # Dataset histórico de acciones de Coca-Cola (CSV)
├── docs/                   # Memoria Técnica completa con análisis de negocio
├── output/                 # Gráficos generados (Forecasting, Descomposición, etc.)
├── analysis.R              # Script principal (ETL, Modelado, Validación y Forecasting)
└── README.md               # Documentación del repositorio
```

---

## Requisitos e Instalación

Este proyecto ha sido desarrollado en R. Para replicar el análisis, asegúrate de instalar las dependencias clave.

1. Clona el repositorio:

    ```Bash
    git clone https://github.com/paulaschez/arima-stock-forecast-cocacola
    cd arima-stock-forecast-cocacola
    ```

2. Instala las librerías necesarias ejecutando los siguientes comandos en tu consola de R o RStudio:

    ```R
    install.packages(c("forecast", "tseries", "lubridate", "dplyr", "ggplot2"))
    ```

3. Ejecuta el script `analysis.R`. El código procesará el archivo `.csv`, trazará las gráficas de descomposición, evaluará el test de Ljung-Box y generará el gráfico predictivo (Forecasting) con los intervalos de confianza (80% y 95%).