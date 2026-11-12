import { Component } from '@angular/core';
import { bootstrapApplication } from '@angular/platform-browser';

@Component({
  selector: 'app-root',
  standalone: true,
  template: `
    <main style="font-family: system-ui, sans-serif; padding: 2rem; max-width: 800px; margin: 0 auto;">
      <h1>Portal de Operaciones - Starter Kit</h1>
      <p>Aplicacion web desplegada mediante pipeline de integracion y entrega continua.</p>
    </main>
  `
})
export class AppComponent {}

bootstrapApplication(AppComponent).catch(err => console.error(err));

