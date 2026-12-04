# ADR 0004 — Rendimiento como contrato de producto

Fecha: 2026-09-17  
Estado: Aceptado

## Contexto

En un editor directo, latencia y stutter cambian la precisión percibida y la confianza, no sólo la comodidad. Objetivos vagos tienden a degradarse al añadir funciones.

## Decisión

Vectory trata rendimiento como contrato verificable: 120 FPS cuando sea posible, 60 FPS estables como suelo de los escenarios soportados, con presupuestos, fixtures, instrumentación y puertas de regresión.

## Consecuencias

- Toda función visual considera coste y degradación.
- Los promedios no bastan; se observan percentiles y rachas.
- Las decisiones de UI, efectos y arquitectura se pueden rechazar por presupuesto.
- El hardware objetivo y los umbrales se versionan con evidencia.

## Alternativas consideradas

- Optimizar al final: rechazado porque las decisiones tempranas dominan el frame pacing.

