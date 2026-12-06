// Arranque local explícito. No altera la configuración de producción.
const path = require('path');
require('dotenv').config({ path: path.join(__dirname, '..', '.env') });

// Evita cualquier conexión a la BD real al probar el chat en esta modalidad.
process.env.DATABASE_URL = '';
process.env.VERCEL = '';

if (process.argv.includes('--demo')) {
  // La demostración nunca envía preguntas al proveedor, aunque exista una clave.
  process.env.HABITS_AI_ENABLED = 'false';
  process.env.HABITS_OPENROUTER_API_KEY = '';
  process.env.OPENROUTER_API_KEY = '';
  console.log('Asesor de hábitos: demostración sin IA ni PostgreSQL.');
} else {
  console.log('Asesor de hábitos: backend local sin PostgreSQL; IA según configuración.');
}

require('../server');
