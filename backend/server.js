const path = require('path');
require('dotenv').config({ path: path.join(__dirname, '.env') });
const express = require('express');
const cors = require('cors');
const { Pool } = require('pg');
const { generateOpenRouterAdvice } = require('./services/openrouter_service');
const { retrieveRelevantKnowledge } = require('./rag/retriever');
const { FINANCIAL_KNOWLEDGE_BASE } = require('./rag/knowledge_base');
const { validateHabitAdvisorInput, generateHabitAdvice } = require('./services/habits_advisor_service');

const app = express();
app.use(cors());
app.use(express.json());

const PORT = process.env.PORT || 3000;

// El "día" de los hábitos se calcula en hora local de Perú (UTC-5 fijo, sin
// horario de verano), no en UTC. Antes se usaba `toISOString()`, cuyo corte a
// medianoche UTC (19:00 en Perú) desincronizaba al cliente con el servidor.
const TZ_OFFSET_MS = -5 * 60 * 60 * 1000;
const localDateStr = (date = new Date()) =>
  new Date(date.getTime() + TZ_OFFSET_MS).toISOString().split('T')[0];

const HABIT_BASE_POINTS = 10;
const HABIT_STREAK_BONUS = 15;
const HABIT_BONUS_INTERVAL = 7;
const habitResponse = habit => ({ ...habit, points_reward: HABIT_BASE_POINTS });

// Configuración de PostgreSQL en Neon
let pool = null;
let useMockDb = false;

if (process.env.DATABASE_URL) {
  try {
    pool = new Pool({
      connectionString: process.env.DATABASE_URL,
      ssl: { rejectUnauthorized: false },
      max: 10,
      idleTimeoutMillis: 30000,
      connectionTimeoutMillis: 5000,
      keepAlive: true,
    });

    pool.on('error', (err) => {
      console.error("⚠️ Error imprevisto en cliente inactivo del pool de Neon:", err.message);
    });

    console.log("🌱 Conexión configurada para Neon PostgreSQL");
    pool.query(`
      CREATE TABLE IF NOT EXISTS accounts (
        id VARCHAR(255) PRIMARY KEY,
        name VARCHAR(255) NOT NULL,
        created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
      );
      ALTER TABLE users ADD COLUMN IF NOT EXISTS monthly_income DECIMAL(12, 2) DEFAULT 1500.00;
      ALTER TABLE users ADD COLUMN IF NOT EXISTS account_id VARCHAR(255);
      ALTER TABLE users ADD COLUMN IF NOT EXISTS role VARCHAR(50) DEFAULT 'owner';
      ALTER TABLE users ADD COLUMN IF NOT EXISTS last_active_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP;
      ALTER TABLE users ADD COLUMN IF NOT EXISTS total_session_seconds INT DEFAULT 0;
      ALTER TABLE savings_missions ADD COLUMN IF NOT EXISTS is_shared BOOLEAN DEFAULT FALSE;
      ALTER TABLE savings_missions ADD COLUMN IF NOT EXISTS category VARCHAR(100) DEFAULT 'General';
    `)
      .then(() => console.log("✅ Tablas y columnas Neon verificadas/migradas"))
      .catch(e => console.error("⚠️ Error ejecutando migraciones iniciales Neon:", e.message));
  } catch (err) {
    console.error("❌ Error inicializando pool de Postgres:", err.message);
    useMockDb = true;
  }
} else {
  console.log("⚠️ DATABASE_URL no encontrada en .env. Se usará base de datos en memoria para pruebas locales.");
  useMockDb = true;
}

// === BASE DE DATOS EN MEMORIA (FALLBACK) ===
const mockDb = {
  users: [
    { id: "google_mock_123", email: "marca@example.com", name: "Marcio A.", avatar_url: "https://api.dicebear.com/7.x/bottts/png?seed=Marcio", points: 120, streak: 3, monthly_income: 2000.00, created_at: new Date() }
  ],
  expenses: [
    { id: 1, user_id: "google_mock_123", amount: 12.50, category: "Comida", subcategory: "Pollo con Arroz", description: "Almuerzo ejecutivo", date: new Date(Date.now() - 3600000 * 2).toISOString(), recurrence: "once" },
    { id: 2, user_id: "google_mock_123", amount: 45.00, category: "Comida", subcategory: "Mercado semanal", description: "Verduras y pollo en el súper", date: new Date(Date.now() - 3600000 * 24).toISOString(), recurrence: "once" },
    { id: 3, user_id: "google_mock_123", amount: 150.00, category: "Universidad", subcategory: "Pensión mensual", description: "Pago cuota universidad", date: new Date(Date.now() - 3600000 * 48).toISOString(), recurrence: "monthly" },
    { id: 4, user_id: "google_mock_123", amount: 15.00, category: "Transporte", subcategory: "Taxi", description: "Regreso a casa tarde", date: new Date(Date.now() - 3600000 * 12).toISOString(), recurrence: "once" },
    { id: 5, user_id: "google_mock_123", amount: 30.00, category: "Gym", subcategory: "Suplementos", description: "Proteína", date: new Date().toISOString(), recurrence: "once" }
  ],
  savings_missions: [
    { id: 1, user_id: "google_mock_123", title: "Pagar Semestre Universidad", target_amount: 1500.00, current_amount: 350.00, deadline: "2026-12-15", icon_name: "school", is_completed: false },
    { id: 2, user_id: "google_mock_123", title: "Membresía Anual Gym", target_amount: 200.00, current_amount: 90.00, deadline: "2026-10-01", icon_name: "fitness_center", is_completed: false },
    { id: 3, user_id: "google_mock_123", title: "Fondo de Ahorro para Viaje", target_amount: 600.00, current_amount: 600.00, deadline: "2026-07-20", icon_name: "flight", is_completed: true }
  ],
  habits: [
    { id: 1, user_id: "google_mock_123", title: "Levantarme a las 6:00 AM", description: "Aprovechar las primeras horas del día.", points_reward: HABIT_BASE_POINTS, streak: 3, last_completed_at: localDateStr(new Date(Date.now() - 3600000 * 24)) },
    { id: 2, user_id: "google_mock_123", title: "Comer en casa (No Restaurante)", description: "Cocinar almuerzo o cena para ahorrar.", points_reward: 10, streak: 1, last_completed_at: null },
    { id: 3, user_id: "google_mock_123", title: "Registrar gastos diarios", description: "Ingresar todo lo gastado antes de dormir.", points_reward: 10, streak: 5, last_completed_at: localDateStr() },
    { id: 4, user_id: "google_mock_123", title: "Ahorrar S/. 10 diarios", description: "Pasar S/. 10 directamente a tu alcancía.", points_reward: HABIT_BASE_POINTS, streak: 0, last_completed_at: null }
  ],
  user_points_history: []
};

// === MIDDLEWARE DE AUTENTICACIÓN SIMPLIFICADO ===
// Para fines de desarrollo rápido, si viene el header 'Authorization', tomamos el token.
// Si el token es 'mock_user' o similar, usamos el ID de prueba.
async function getUserId(req) {
  const authHeader = req.headers.authorization;
  if (!authHeader) return "google_mock_123"; // ID por defecto de desarrollo
  
  const token = authHeader.replace("Bearer ", "");
  if (token === "null" || token === "undefined" || token.startsWith("mock_")) {
    return "google_mock_123";
  }
  
  // Aquí iría la verificación real con google-auth-library:
  // const ticket = await client.verifyIdToken({ idToken: token, audience: CLIENT_ID });
  // const payload = ticket.getPayload();
  // return payload['sub']; // Google user ID
  return token; 
}

// === ENDPOINTS DE USUARIO Y LOGIN ===
app.post('/api/auth/google', async (req, res) => {
  const { id, email, name, avatar_url, monthly_income } = req.body;
  if (!id || !email) {
    return res.status(400).json({ error: "Faltan datos de usuario necesarios." });
  }

  const incomeVal = monthly_income ? parseFloat(monthly_income) : 1500.00;

  if (useMockDb) {
    let user = mockDb.users.find(u => u.id === id);
    if (!user) {
      user = { 
        id, 
        email, 
        name, 
        avatar_url: avatar_url || `https://api.dicebear.com/7.x/bottts/png?seed=${name}`, 
        points: 0, 
        streak: 0, 
        monthly_income: incomeVal,
        created_at: new Date() 
      };
      mockDb.users.push(user);
    }
    return res.json(user);
  } else {
    try {
      const selectRes = await pool.query('SELECT * FROM users WHERE id = $1', [id]);
      if (selectRes.rows.length > 0) {
        return res.json(selectRes.rows[0]);
      }
      
      const insertRes = await pool.query(
        'INSERT INTO users (id, email, name, avatar_url, monthly_income) VALUES ($1, $2, $3, $4, $5) RETURNING *',
        [id, email, name, avatar_url || `https://api.dicebear.com/7.x/bottts/png?seed=${name}`, incomeVal]
      );
      
      // Crear algunos hábitos por defecto
      const defaultHabits = [
        ["Levantarme a las 6:00 AM", "Aprovechar las primeras horas del día.", HABIT_BASE_POINTS],
        ["Comer en casa (No Restaurante)", "Cocinar almuerzo o cena para ahorrar.", HABIT_BASE_POINTS],
        ["Registrar gastos diarios", "Ingresar todo lo gastado antes de dormir.", HABIT_BASE_POINTS],
        ["Ahorrar $5 dólares diarios", "Pasar $5 directamente a tu alcancía.", HABIT_BASE_POINTS]
      ];
      for (const h of defaultHabits) {
        await pool.query('INSERT INTO habits (user_id, title, description, points_reward) VALUES ($1, $2, $3, $4)', [id, h[0], h[1], h[2]]);
      }

      return res.json(insertRes.rows[0]);
    } catch (err) {
      console.error(err);
      return res.status(500).json({ error: "Error en el servidor al autenticar con Google" });
    }
  }
});

// === ENDPOINT PARA ACTUALIZAR INGRESOS MENSUALES ===
app.put('/api/user/income', async (req, res) => {
  const userId = await getUserId(req);
  const { monthly_income } = req.body;
  if (monthly_income === undefined || isNaN(parseFloat(monthly_income))) {
    return res.status(400).json({ error: "Monto de ingresos inválido." });
  }

  const incomeVal = parseFloat(monthly_income);

  if (useMockDb) {
    const user = mockDb.users.find(u => u.id === userId);
    if (!user) return res.status(404).json({ error: "Usuario no encontrado" });
    user.monthly_income = incomeVal;
    return res.json(user);
  } else {
    try {
      const updateRes = await pool.query(
        'UPDATE users SET monthly_income = $1 WHERE id = $2 RETURNING *',
        [incomeVal, userId]
      );
      if (updateRes.rows.length === 0) return res.status(404).json({ error: "Usuario no encontrado" });
      return res.json(updateRes.rows[0]);
    } catch (err) {
      return res.status(500).json({ error: err.message });
    }
  }
});

// Obtener perfil del usuario
app.get('/api/user/profile', async (req, res) => {
  const userId = await getUserId(req);
  if (useMockDb) {
    const user = mockDb.users.find(u => u.id === userId);
    return user ? res.json(user) : res.status(404).json({ error: "Usuario no encontrado" });
  } else {
    try {
      const userRes = await pool.query('SELECT * FROM users WHERE id = $1', [userId]);
      return userRes.rows.length > 0 ? res.json(userRes.rows[0]) : res.status(404).json({ error: "Usuario no encontrado" });
    } catch (err) {
      return res.status(500).json({ error: err.message });
    }
  }
});

// === ENDPOINTS DE GASTOS ===
app.get('/api/expenses', async (req, res) => {
  const userId = await getUserId(req);
  if (useMockDb) {
    const userExpenses = mockDb.expenses.filter(e => e.user_id === userId);
    return res.json(userExpenses.sort((a, b) => new Date(b.date) - new Date(a.date)));
  } else {
    try {
      const expRes = await pool.query('SELECT * FROM expenses WHERE user_id = $1 ORDER BY date DESC', [userId]);
      return res.json(expRes.rows);
    } catch (err) {
      return res.status(500).json({ error: err.message });
    }
  }
});

app.post('/api/expenses', async (req, res) => {
  const userId = await getUserId(req);
  const { amount, category, subcategory, description, date, recurrence } = req.body;
  
  if (!amount || !category || !subcategory) {
    return res.status(400).json({ error: "Monto, categoría y subcategoría son obligatorios" });
  }

  const newExpense = {
    amount: parseFloat(amount),
    category,
    subcategory,
    description: description || "",
    date: date || new Date().toISOString(),
    recurrence: recurrence || "once"
  };

  if (useMockDb) {
    newExpense.id = mockDb.expenses.length + 1;
    newExpense.user_id = userId;
    mockDb.expenses.push(newExpense);
    return res.status(201).json(newExpense);
  } else {
    try {
      const insertRes = await pool.query(
        'INSERT INTO expenses (user_id, amount, category, subcategory, description, date, recurrence) VALUES ($1, $2, $3, $4, $5, $6, $7) RETURNING *',
        [userId, newExpense.amount, newExpense.category, newExpense.subcategory, newExpense.description, newExpense.date, newExpense.recurrence]
      );
      return res.status(201).json(insertRes.rows[0]);
    } catch (err) {
      return res.status(500).json({ error: err.message });
    }
  }
});

app.delete('/api/expenses/:id', async (req, res) => {
  const expenseId = parseInt(req.params.id);
  const userId = await getUserId(req);

  if (useMockDb) {
    const idx = mockDb.expenses.findIndex(e => e.id === expenseId && e.user_id === userId);
    if (idx === -1) return res.status(404).json({ error: "Gasto no encontrado" });
    mockDb.expenses.splice(idx, 1);
    return res.json({ success: true });
  } else {
    try {
      const deleteRes = await pool.query('DELETE FROM expenses WHERE id = $1 AND user_id = $2', [expenseId, userId]);
      if (deleteRes.rowCount === 0) return res.status(404).json({ error: "Gasto no encontrado" });
      return res.json({ success: true });
    } catch (err) {
      return res.status(500).json({ error: err.message });
    }
  }
});

// === ENDPOINTS DE MISIONES DE AHORRO ===
app.get('/api/savings-missions', async (req, res) => {
  const userId = await getUserId(req);
  if (useMockDb) {
    const userMissions = mockDb.savings_missions.filter(m => m.user_id === userId);
    return res.json(userMissions);
  } else {
    try {
      const missionsRes = await pool.query('SELECT * FROM savings_missions WHERE user_id = $1 ORDER BY is_completed ASC, created_at DESC', [userId]);
      return res.json(missionsRes.rows);
    } catch (err) {
      return res.status(500).json({ error: err.message });
    }
  }
});

app.post('/api/savings-missions', async (req, res) => {
  const userId = await getUserId(req);
  const { title, target_amount, deadline, icon_name } = req.body;

  if (!title || !target_amount) {
    return res.status(400).json({ error: "Título y monto objetivo son requeridos" });
  }

  const newMission = {
    title,
    target_amount: parseFloat(target_amount),
    current_amount: 0.0,
    deadline: deadline || null,
    icon_name: icon_name || 'savings',
    is_completed: false
  };

  if (useMockDb) {
    newMission.id = mockDb.savings_missions.length + 1;
    newMission.user_id = userId;
    mockDb.savings_missions.push(newMission);
    return res.status(201).json(newMission);
  } else {
    try {
      const insertRes = await pool.query(
        'INSERT INTO savings_missions (user_id, title, target_amount, deadline, icon_name) VALUES ($1, $2, $3, $4, $5) RETURNING *',
        [userId, newMission.title, newMission.target_amount, newMission.deadline, newMission.icon_name]
      );
      return res.status(201).json(insertRes.rows[0]);
    } catch (err) {
      return res.status(500).json({ error: err.message });
    }
  }
});

// Aportar ahorro a una misión
app.post('/api/savings-missions/:id/save', async (req, res) => {
  const missionId = parseInt(req.params.id);
  const userId = await getUserId(req);
  const { amount } = req.body;

  if (!amount || parseFloat(amount) <= 0) {
    return res.status(400).json({ error: "Monto de ahorro inválido" });
  }

  const saveVal = parseFloat(amount);

  if (useMockDb) {
    const mission = mockDb.savings_missions.find(m => m.id === missionId && m.user_id === userId);
    if (!mission) return res.status(404).json({ error: "Misión no encontrada" });
    
    mission.current_amount = parseFloat(mission.current_amount) + saveVal;
    if (mission.current_amount >= mission.target_amount) {
      mission.current_amount = mission.target_amount;
      if (!mission.is_completed) {
        mission.is_completed = true;
        // Bonificación por completar misión: 100 puntos
        const user = mockDb.users.find(u => u.id === userId);
        if (user) user.points += 100;
        mockDb.user_points_history.push({
          user_id: userId,
          points: 100,
          reason: `Completó misión: ${mission.title}`,
          created_at: new Date().toISOString()
        });
      }
    }
    return res.json({ mission, points_awarded: mission.is_completed ? 100 : 0 });
  } else {
    try {
      // 1. Obtener la misión
      const mRes = await pool.query('SELECT * FROM savings_missions WHERE id = $1 AND user_id = $2', [missionId, userId]);
      if (mRes.rows.length === 0) return res.status(404).json({ error: "Misión no encontrada" });
      
      const mission = mRes.rows[0];
      const newAmount = Math.min(parseFloat(mission.current_amount) + saveVal, parseFloat(mission.target_amount));
      const justCompleted = !mission.is_completed && newAmount >= parseFloat(mission.target_amount);
      
      // 2. Actualizar misión
      const updateRes = await pool.query(
        'UPDATE savings_missions SET current_amount = $1, is_completed = $2 WHERE id = $3 RETURNING *',
        [newAmount, mission.is_completed || justCompleted, missionId]
      );

      let pointsAwarded = 0;
      if (justCompleted) {
        pointsAwarded = 100;
        await pool.query('UPDATE users SET points = points + $1 WHERE id = $2', [pointsAwarded, userId]);
        await pool.query('INSERT INTO user_points_history (user_id, points, reason) VALUES ($1, $2, $3)', [userId, pointsAwarded, `Completó misión: ${mission.title}`]);
      }

      return res.json({ mission: updateRes.rows[0], points_awarded: pointsAwarded });
    } catch (err) {
      return res.status(500).json({ error: err.message });
    }
  }
});

// === ENDPOINTS DE HÁBITOS ===
// El chat solo procesa texto: no obtiene identidad, perfil ni registros de BD.
let activeHabitAdvisorRequests = 0;
app.post('/api/habits/advisor', async (req, res) => {
  res.set('Cache-Control', 'no-store');
  const input = validateHabitAdvisorInput(req.body);
  if (input.error) return res.status(400).json({ error: input.error });
  if (activeHabitAdvisorRequests >= 4) {
    return res.status(503).json({ error: 'El asesor está ocupado. Reintenta en un momento.' });
  }
  activeHabitAdvisorRequests += 1;
  try {
    return res.json(await generateHabitAdvice(input));
  } catch (_) {
    return res.status(503).json({ error: 'No se pudo consultar al asesor.' });
  } finally {
    activeHabitAdvisorRequests -= 1;
  }
});

const cleanHabitTitle = title => title.trim().replace(/\s+/g, ' ');
const normalizeHabitTitle = title => cleanHabitTitle(title).toLowerCase();
const habitInputError = (title, description) => {
  if (typeof title !== 'string' || cleanHabitTitle(title).length < 3 || cleanHabitTitle(title).length > 40) {
    return "El título debe tener entre 3 y 40 caracteres";
  }
  if (typeof description !== 'string' || description.trim().length > 80) {
    return "La descripción debe tener como máximo 80 caracteres";
  }
  return null;
};

// Serializa crear/editar por usuario para impedir duplicados concurrentes,
// sin añadir columnas ni índices al esquema compartido.
async function withHabitTitleLock(userId, work) {
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    await client.query("SELECT pg_advisory_xact_lock(hashtext('salvia:habits'), hashtext($1))", [userId]);
    const result = await work(client);
    await client.query('COMMIT');
    return result;
  } catch (error) {
    try {
      await client.query('ROLLBACK');
    } catch (rollbackError) {
      console.error("Error al revertir edición de hábitos:", rollbackError.message);
    }
    throw error;
  } finally {
    client.release();
  }
}

app.get('/api/habits', async (req, res) => {
  const userId = await getUserId(req);
  if (useMockDb) {
    const userHabits = mockDb.habits.filter(h => h.user_id === userId);
    return res.json(userHabits.map(habitResponse));
  } else {
    try {
      const habitsRes = await pool.query('SELECT *, last_completed_at::text AS last_completed_at FROM habits WHERE user_id = $1 ORDER BY created_at ASC', [userId]);
      return res.json(habitsRes.rows.map(habitResponse));
    } catch (err) {
      return res.status(500).json({ error: err.message });
    }
  }
});

// Crear nuevo hábito personalizado
app.post('/api/habits', async (req, res) => {
  const userId = await getUserId(req);
  const { title, description = '' } = req.body || {};
  const validationError = habitInputError(title, description);
  if (validationError) return res.status(400).json({ error: validationError });

  const newHabit = {
    title: cleanHabitTitle(title),
    description: description.trim(),
    points_reward: HABIT_BASE_POINTS,
    streak: 0,
    last_completed_at: null
  };

  if (useMockDb) {
    if (mockDb.habits.some(h => h.user_id === userId &&
        normalizeHabitTitle(h.title) === normalizeHabitTitle(newHabit.title))) {
      return res.status(409).json({ error: "Ya tienes un hábito con ese nombre" });
    }
    newHabit.id = mockDb.habits.reduce((maxId, habit) => Math.max(maxId, habit.id), 0) + 1;
    newHabit.user_id = userId;
    mockDb.habits.push(newHabit);
    return res.status(201).json(newHabit);
  } else {
    try {
      const result = await withHabitTitleLock(userId, async client => {
        const existing = await client.query('SELECT id, title FROM habits WHERE user_id = $1', [userId]);
        if (existing.rows.some(h => normalizeHabitTitle(h.title) === normalizeHabitTitle(newHabit.title))) {
          return { status: 409, body: { error: "Ya tienes un hábito con ese nombre" } };
        }
        const insertRes = await client.query(
          'INSERT INTO habits (user_id, title, description, points_reward) VALUES ($1, $2, $3, $4) RETURNING *',
          [userId, newHabit.title, newHabit.description, newHabit.points_reward]
        );
        return { status: 201, body: insertRes.rows[0] };
      });
      return res.status(result.status).json(result.body);
    } catch (err) {
      return res.status(500).json({ error: err.message });
    }
  }
});

// Marcar hábito como completado (Suma puntos y maneja rachas)
app.post('/api/habits/:id/complete', async (req, res) => {
  const habitId = Number(req.params.id);
  if (!Number.isSafeInteger(habitId) || habitId <= 0) {
    return res.status(400).json({ error: "ID de hábito inválido" });
  }
  const userId = await getUserId(req);

  if (useMockDb) {
    const completionTime = new Date();
    const todayStr = localDateStr(completionTime);
    const habit = mockDb.habits.find(h => h.id === habitId && h.user_id === userId);
    if (!habit) return res.status(404).json({ error: "Hábito no encontrado" });

    if (habit.last_completed_at === todayStr) {
      return res.status(400).json({ error: "Este hábito ya se completó el día de hoy" });
    }

    // Calcular racha (día anterior en hora local)
    const yesterdayStr = localDateStr(new Date(completionTime.getTime() - 24 * 60 * 60 * 1000));

    if (habit.last_completed_at === yesterdayStr) {
      habit.streak += 1;
    } else {
      habit.streak = 1;
    }

    habit.last_completed_at = todayStr;

    // Sumar puntos
    const user = mockDb.users.find(u => u.id === userId);
    let pts = HABIT_BASE_POINTS;
    // Bono por cada semana consecutiva completada.
    if (habit.streak % HABIT_BONUS_INTERVAL === 0) {
      pts += HABIT_STREAK_BONUS;
    }
    
    if (user) {
      user.points += pts;
      user.streak = Math.max(user.streak, habit.streak); // Racha general de la cuenta
    }

    mockDb.user_points_history.push({
      user_id: userId,
      points: pts,
      reason: `Completó hábito: ${habit.title} (Racha ${habit.streak})`,
      created_at: new Date().toISOString()
    });

    return res.json({ habit: habitResponse(habit), points_awarded: pts, current_user_points: user ? user.points : 0 });
  } else {
    let client;
    try {
      client = await pool.connect();
      await client.query('BEGIN');
      // El bloqueo serializa completados del mismo hábito, incluso desde dos dispositivos.
      const hRes = await client.query(
        'SELECT *, last_completed_at::text AS last_completed_at FROM habits WHERE id = $1 AND user_id = $2 FOR UPDATE',
        [habitId, userId]
      );
      if (hRes.rows.length === 0) {
        await client.query('ROLLBACK');
        return res.status(404).json({ error: "Hábito no encontrado" });
      }

      const habit = hRes.rows[0];
      // Se fija el día después de obtener el bloqueo, por si la espera cruzó medianoche.
      const completionTime = new Date();
      const todayStr = localDateStr(completionTime);
      if (habit.last_completed_at === todayStr) {
        await client.query('ROLLBACK');
        return res.status(400).json({ error: "Este hábito ya se completó hoy" });
      }

      // Evaluar racha (día anterior en hora local)
      const yesterdayStr = localDateStr(new Date(completionTime.getTime() - 24 * 60 * 60 * 1000));

      let newStreak = 1;
      if (habit.last_completed_at === yesterdayStr) {
        newStreak = parseInt(habit.streak) + 1;
      }

      let pts = HABIT_BASE_POINTS;
      if (newStreak % HABIT_BONUS_INTERVAL === 0) pts += HABIT_STREAK_BONUS;

      // Actualizar hábito
      const updateHabitRes = await client.query(
        'UPDATE habits SET streak = $1, last_completed_at = $2 WHERE id = $3 AND user_id = $4 RETURNING *, last_completed_at::text AS last_completed_at',
        [newStreak, todayStr, habitId, userId]
      );

      // Actualizar usuario
      const updateUserRes = await client.query(
        'UPDATE users SET points = points + $1, streak = GREATEST(streak, $2) WHERE id = $3 RETURNING *',
        [pts, newStreak, userId]
      );

      // Insertar historial de puntos
      await client.query(
        'INSERT INTO user_points_history (user_id, points, reason) VALUES ($1, $2, $3)',
        [userId, pts, `Completó hábito: ${habit.title} (Racha ${newStreak})`]
      );

      await client.query('COMMIT');
      return res.json({
        habit: habitResponse(updateHabitRes.rows[0]),
        points_awarded: pts,
        current_user_points: updateUserRes.rows[0].points
      });
    } catch (err) {
      if (client) {
        try {
          await client.query('ROLLBACK');
        } catch (rollbackError) {
          console.error("Error al revertir completado de hábito:", rollbackError.message);
        }
      }
      console.error("Error al completar hábito:", err.message);
      return res.status(500).json({ error: "No se pudo completar el hábito" });
    } finally {
      if (client) client.release();
    }
  }
});

// === ENDPOINT DE TABLA DE CLASIFICACIÓN ===
app.get('/api/leaderboard', async (req, res) => {
  if (useMockDb) {
    // Retornamos la lista ordenada de usuarios (incluyendo bots para hacerlo llamativo)
    const bots = [
      { id: "bot1", name: "Sofía Financiera (Bot)", avatar_url: "https://api.dicebear.com/7.x/bottts/png?seed=Sofia", points: 340, streak: 8 },
      { id: "bot2", name: "Mateo Ahorrador (Bot)", avatar_url: "https://api.dicebear.com/7.x/bottts/png?seed=Mateo", points: 210, streak: 5 },
      { id: "bot3", name: "Valeria Inversora (Bot)", avatar_url: "https://api.dicebear.com/7.x/bottts/png?seed=Valeria", points: 95, streak: 2 }
    ];
    const allUsers = [...mockDb.users, ...bots];
    allUsers.sort((a, b) => b.points - a.points);
    return res.json(allUsers);
  } else {
    try {
      // Tomamos los usuarios reales ordenados por puntos
      const leadRes = await pool.query('SELECT id, name, avatar_url, points, streak FROM users ORDER BY points DESC LIMIT 15');
      
      // Si hay pocos usuarios, agregamos bots divertidos para motivar al usuario
      let list = leadRes.rows;
      if (list.length < 4) {
        const bots = [
          { id: "bot1", name: "Sofía Financiera (Bot)", avatar_url: "https://api.dicebear.com/7.x/bottts/png?seed=Sofia", points: 340, streak: 8 },
          { id: "bot2", name: "Mateo Ahorrador (Bot)", avatar_url: "https://api.dicebear.com/7.x/bottts/png?seed=Mateo", points: 210, streak: 5 },
          { id: "bot3", name: "Valeria Inversora (Bot)", avatar_url: "https://api.dicebear.com/7.x/bottts/png?seed=Valeria", points: 95, streak: 2 }
        ];
        list = [...list, ...bots].sort((a, b) => b.points - a.points);
      }
      return res.json(list);
    } catch (err) {
      return res.status(500).json({ error: err.message });
    }
  }
});

// === ENDPOINT DEL ASESOR FINANCIERO (CONSEJERO) ===
app.get('/api/financial-advisor', async (req, res) => {
  const userId = await getUserId(req);
  let userExpenses = [];
  let userMissions = [];
  let userScore = 100;
  let tips = [];
  let status = "Excelente";

  if (useMockDb) {
    userExpenses = mockDb.expenses.filter(e => e.user_id === userId);
    userMissions = mockDb.savings_missions.filter(m => m.user_id === userId && !m.is_completed);
  } else {
    try {
      const exp = await pool.query('SELECT * FROM expenses WHERE user_id = $1', [userId]);
      const mis = await pool.query('SELECT * FROM savings_missions WHERE user_id = $1 AND is_completed = false', [userId]);
      userExpenses = exp.rows;
      userMissions = mis.rows;
    } catch (err) {
      return res.status(500).json({ error: err.message });
    }
  }

  let monthlyBudget = 1500.0;
  if (useMockDb) {
    const userObj = mockDb.users.find(u => u.id === userId);
    if (userObj && userObj.monthly_income) {
      monthlyBudget = parseFloat(userObj.monthly_income);
    }
  } else {
    try {
      const userRes = await pool.query('SELECT monthly_income FROM users WHERE id = $1', [userId]);
      if (userRes.rows.length > 0 && userRes.rows[0].monthly_income) {
        monthlyBudget = parseFloat(userRes.rows[0].monthly_income);
      }
    } catch (_) {}
  }

  // Lógica de diagnóstico financiero:
  // Tomamos los gastos de los últimos 30 días
  const oneMonthAgo = Date.now() - 3600000 * 24 * 30;
  const recentExpenses = userExpenses.filter(e => new Date(e.date).getTime() >= oneMonthAgo);
  
  const totalSpent = recentExpenses.reduce((acc, e) => acc + parseFloat(e.amount), 0);
  
  // Categorizar gastos
  const catSummary = {};
  recentExpenses.forEach(e => {
    catSummary[e.category] = (catSummary[e.category] || 0) + parseFloat(e.amount);
  });

  // Calculamos el perfil
  const foodSpent = catSummary["Comida"] || 0;
  const uniSpent = catSummary["Universidad"] || 0;
  const leisureSpent = catSummary["Ocio"] || 0;

  if (totalSpent > monthlyBudget) {
    userScore -= 30;
    tips.push(`Has superado tu presupuesto mensual de S/. ${monthlyBudget.toFixed(2)}. Intenta posponer compras no esenciales.`);
  } else if (totalSpent > monthlyBudget * 0.75) {
    userScore -= 15;
    tips.push(`Estás cerca de alcanzar el límite de tu presupuesto de S/. ${monthlyBudget.toFixed(2)}. Revisa tus gastos diarios.`);
  }

  // Analizar gastos en ocio
  if (leisureSpent > monthlyBudget * 0.20) {
    userScore -= 15;
    tips.push(`Tus gastos en Ocio (S/. ${leisureSpent.toFixed(2)}) superan el 20% de tu presupuesto. Aquí hay una gran oportunidad para recortar y ahorrar.`);
  }

  // Analizar comida fuera vs almuerzos
  if (foodSpent > monthlyBudget * 0.35) {
    userScore -= 10;
    tips.push(`Has gastado bastante en Comida (S/. ${foodSpent.toFixed(2)}). Si preparas almuerzos rápidos o pollo en casa en lugar de comer fuera, podrías ahorrar unos S/. 120 al mes.`);
  }

  // Dar consejos basados en misiones activas
  if (userMissions.length > 0) {
    const mainMission = userMissions[0];
    const missing = parseFloat(mainMission.target_amount) - parseFloat(mainMission.current_amount);
    
    if (leisureSpent > 0) {
      const redirectPotential = Math.min(leisureSpent * 0.5, missing);
      tips.push(`💡 Consejo del Asesor Rústico: Si desvías la mitad de tus gastos de Ocio hacia la misión "${mainMission.title}", juntarás S/. ${redirectPotential.toFixed(2)} adicionales este mes.`);
    }
  } else {
    tips.push("¡No tienes misiones de ahorro activas! Configura una misión (ej. 'Comprar Laptop' o 'Pagar Gimnasio') para tener un propósito claro.");
  }

  // Evaluar estado general
  if (userScore >= 85) {
    status = "Excelente";
  } else if (userScore >= 60) {
    status = "Moderado";
  } else {
    status = "Crítico";
  }

  if (tips.length === 0) {
    tips.push("Tus finanzas lucen sanas y balanceadas. ¡Sigue con este excelente ritmo y no olvides completar tus hábitos!");
  }

  return res.json({
    score: userScore,
    status,
    total_spent_30_days: totalSpent,
    category_summary: catSummary,
    tips
  });
});

// === ENDPOINT: ASESOR FINANCIERO Y MONITOREO CON IA (OpenRouter + RAG) ===
async function handleAiAdvisorRequest(req, res) {
  try {
    const { user_id, question } = req.body || {};
    const targetUserId = user_id || (await getUserId(req));

    // Obtener contexto de finanzas y hábitos del usuario
    let user = null;
    let missions = [];
    let recentExpenses = [];
    let habits = [];

    if (useMockDb) {
      user = mockDb.users.find(u => u.id === targetUserId) || mockDb.users[0];
      missions = mockDb.savings_missions.filter(m => m.user_id === user.id);
      recentExpenses = mockDb.expenses.filter(e => e.user_id === user.id);
      habits = mockDb.habits.filter(h => h.user_id === user.id);
    } else {
      const userRes = await pool.query('SELECT * FROM users WHERE id = $1', [targetUserId]);
      user = userRes.rows[0];
      const resolvedId = user?.id || targetUserId;
      const [mRes, expRes, habRes] = await Promise.all([
        pool.query('SELECT * FROM savings_missions WHERE user_id = $1', [resolvedId]),
        pool.query('SELECT * FROM expenses WHERE user_id = $1 ORDER BY date DESC LIMIT 20', [resolvedId]),
        pool.query('SELECT title, streak, points_reward FROM habits WHERE user_id = $1', [resolvedId]),
      ]);
      missions = mRes.rows;
      recentExpenses = expRes.rows;
      habits = habRes.rows;
    }

    const totalSpent = recentExpenses.reduce((s, e) => s + parseFloat(e.amount || 0), 0);
    const activeMissions = missions.filter(m => !m.is_completed);

    // Determinar categoría de mayor gasto para enriquecer la búsqueda RAG
    const byCategory = {};
    for (const exp of recentExpenses) {
      const cat = exp.category || 'Otros';
      byCategory[cat] = (byCategory[cat] || 0) + parseFloat(exp.amount || 0);
    }
    const topExpenseCategory = Object.entries(byCategory).sort((a, b) => b[1] - a[1])[0]?.[0] || '';
    const habitsStreakAvg = habits.length
      ? habits.reduce((s, h) => s + Number(h.streak || 0), 0) / habits.length
      : 0;

    const advice = await generateOpenRouterAdvice({
      question: typeof question === 'string' ? question.trim() : '',
      profile: {
        monthlyIncome: parseFloat(user?.monthly_income || 1500),
        totalSpent,
        topExpenseCategory,
        activeMissions: activeMissions.map(m => ({
          title: m.title,
          meta: m.target_amount,
          actual: m.current_amount,
          deadline: m.deadline,
        })),
        habits: habits.map(h => ({ title: h.title, streak: h.streak || 0 })),
        habitsStreakAvg,
      },
    });

    return res.json(advice);
  } catch (err) {
    console.error("Error en asesor IA (OpenRouter + RAG):", err.message);
    res.status(500).json({ error: 'Error procesando recomendación de IA' });
  }
}

app.post('/api/ai/savings-advisor', handleAiAdvisorRequest);
app.post('/api/ai/ask', handleAiAdvisorRequest);

// Consultar base de conocimiento RAG (Finanzas y Buenos Hábitos)
app.get('/api/ai/knowledge', (req, res) => {
  const { q, category, limit } = req.query;
  if (q) {
    const results = retrieveRelevantKnowledge({
      query: String(q),
      category: category ? String(category) : null,
      topK: Math.min(12, Math.max(1, parseInt(limit, 10) || 4)),
    });
    return res.json({ count: results.length, items: results });
  }
  const items = category
    ? FINANCIAL_KNOWLEDGE_BASE.filter(d => d.category === String(category))
    : FINANCIAL_KNOWLEDGE_BASE;
  return res.json({ count: items.length, items });
});

// Editar únicamente los datos configurables; no reinicia rachas ni premios.
app.put('/api/habits/:id', async (req, res) => {
  const habitId = Number(req.params.id);
  const { title, description = '' } = req.body || {};

  if (!Number.isSafeInteger(habitId) || habitId <= 0) {
    return res.status(400).json({ error: "ID de hábito inválido" });
  }
  const validationError = habitInputError(title, description);
  if (validationError) return res.status(400).json({ error: validationError });
  try {
    const userId = await getUserId(req);
    const changes = { title: cleanHabitTitle(title), description: description.trim(), points_reward: HABIT_BASE_POINTS };
    if (useMockDb) {
      const habit = mockDb.habits.find(h => h.id === habitId && h.user_id === userId);
      if (!habit) return res.status(404).json({ error: "Hábito no encontrado" });
      if (mockDb.habits.some(h => h.user_id === userId && h.id !== habitId &&
          normalizeHabitTitle(h.title) === normalizeHabitTitle(changes.title))) {
        return res.status(409).json({ error: "Ya tienes un hábito con ese nombre" });
      }
      Object.assign(habit, changes);
      return res.json(habit);
    }

    const result = await withHabitTitleLock(userId, async client => {
      const existing = await client.query('SELECT id, title FROM habits WHERE user_id = $1', [userId]);
      if (!existing.rows.some(h => h.id === habitId)) {
        return { status: 404, body: { error: "Hábito no encontrado" } };
      }
      if (existing.rows.some(h => h.id !== habitId &&
          normalizeHabitTitle(h.title) === normalizeHabitTitle(changes.title))) {
        return { status: 409, body: { error: "Ya tienes un hábito con ese nombre" } };
      }
      const updated = await client.query(
        'UPDATE habits SET title = $1, description = $2, points_reward = $3 WHERE id = $4 AND user_id = $5 RETURNING *, last_completed_at::text AS last_completed_at',
        [changes.title, changes.description, changes.points_reward, habitId, userId]
      );
      return updated.rowCount === 0
        ? { status: 404, body: { error: "Hábito no encontrado" } }
        : { status: 200, body: updated.rows[0] };
    });
    return res.status(result.status).json(result.body);
  } catch (err) {
    console.error("Error al editar hábito:", err.message);
    return res.status(500).json({ error: "No se pudo editar el hábito" });
  }
});

// Los puntos y su historial se conservan aunque el hábito se elimine.
app.delete('/api/habits/:id', async (req, res) => {
  const habitId = Number(req.params.id);
  if (!Number.isSafeInteger(habitId) || habitId <= 0) {
    return res.status(400).json({ error: "ID de hábito inválido" });
  }

  try {
    const userId = await getUserId(req);
    if (useMockDb) {
      const index = mockDb.habits.findIndex(h => h.id === habitId && h.user_id === userId);
      if (index === -1) return res.status(404).json({ error: "Hábito no encontrado" });
      mockDb.habits.splice(index, 1);
      return res.json({ success: true });
    }

    const result = await pool.query(
      'DELETE FROM habits WHERE id = $1 AND user_id = $2',
      [habitId, userId]
    );
    if (result.rowCount === 0) return res.status(404).json({ error: "Hábito no encontrado" });
    return res.json({ success: true });
  } catch (err) {
    console.error("Error al eliminar hábito:", err.message);
    return res.status(500).json({ error: "No se pudo eliminar el hábito" });
  }
});

// === ENDPOINTS: CUENTAS COMPARTIDAS / MULTI-USUARIO ===
app.get('/api/accounts/:id/members', async (req, res) => {
  try {
    const { id } = req.params;
    if (useMockDb) {
      const members = mockDb.users.filter(u => u.account_id === id);
      return res.json({ account_id: id, members });
    }
    const result = await pool.query('SELECT id, email, name, avatar_url, role FROM users WHERE account_id = $1', [id]);
    res.json({ account_id: id, members: result.rows });
  } catch (e) {
    res.status(500).json({ error: e.message });
  }
});

// === ADMINISTRACIÓN Y TELEMETRÍA DE USUARIOS ACTIVOS ===
const ADMIN_EMAIL = (process.env.ADMIN_EMAIL || 'admin@salvia.pe').toLowerCase();
const ADMIN_ACCESS_CODE = process.env.ADMIN_ACCESS_CODE || '999999';
const ADMIN_USER_ID = 'admin_salvia_001';
const ADMIN_TOKEN = 'salvia_admin_session_v1';

app.post('/api/admin/login', async (req, res) => {
  const { identifier, access_code } = req.body || {};
  const cleanId = String(identifier || '').trim().toLowerCase();
  const cleanCode = String(access_code || '').trim();

  if (cleanId !== ADMIN_EMAIL || cleanCode !== ADMIN_ACCESS_CODE) {
    return res.status(401).json({ error: 'Credenciales de administrador inválidas' });
  }

  try {
    if (useMockDb || !pool) {
      let admin = mockDb.users.find(u => u.id === ADMIN_USER_ID);
      if (!admin) {
        admin = {
          id: ADMIN_USER_ID,
          email: ADMIN_EMAIL,
          name: 'Administrador Salvia',
          avatar_url: 'https://api.dicebear.com/7.x/bottts/png?seed=SalviaAdmin',
          points: 0,
          streak: 0,
          monthly_income: 0,
          role: 'admin',
          last_active_at: new Date().toISOString(),
          total_session_seconds: 0,
          created_at: new Date(),
        };
        mockDb.users.push(admin);
      }
      return res.json({ user: admin, token: ADMIN_TOKEN });
    }

    const upsertRes = await pool.query(
      `INSERT INTO users (id, email, name, avatar_url, monthly_income, role, last_active_at)
       VALUES ($1, $2, $3, $4, 0, 'admin', CURRENT_TIMESTAMP)
       ON CONFLICT (id) DO UPDATE SET
         role = 'admin',
         last_active_at = CURRENT_TIMESTAMP
       RETURNING *`,
      [ADMIN_USER_ID, ADMIN_EMAIL, 'Administrador Salvia', 'https://api.dicebear.com/7.x/bottts/png?seed=SalviaAdmin']
    );
    return res.json({ user: upsertRes.rows[0], token: ADMIN_TOKEN });
  } catch (err) {
    console.error('Error en login admin:', err.message);
    return res.status(500).json({ error: 'Error autenticando administrador' });
  }
});

app.post('/api/users/heartbeat', async (req, res) => {
  try {
    const userId = await getUserId(req);
    const rawSec = Number(req.body?.elapsed_seconds ?? 30);
    const elapsedSeconds = Number.isFinite(rawSec) ? Math.min(120, Math.max(0, Math.round(rawSec))) : 30;

    if (useMockDb || !pool) {
      const user = mockDb.users.find(u => u.id === userId);
      if (user) {
        user.last_active_at = new Date().toISOString();
        user.total_session_seconds = (user.total_session_seconds || 0) + elapsedSeconds;
      }
      return res.json({ ok: true, total_session_seconds: user?.total_session_seconds || elapsedSeconds });
    }

    const upd = await pool.query(
      `UPDATE users
       SET last_active_at = CURRENT_TIMESTAMP,
           total_session_seconds = COALESCE(total_session_seconds, 0) + $1
       WHERE id = $2
       RETURNING total_session_seconds`,
      [elapsedSeconds, userId]
    );
    return res.json({ ok: true, total_session_seconds: upd.rows[0]?.total_session_seconds ?? elapsedSeconds });
  } catch (err) {
    return res.status(500).json({ error: 'Error registrando actividad' });
  }
});

app.get('/api/admin/users', async (req, res) => {
  const token = req.headers['x-admin-token'];
  const userId = req.headers['x-user-id'];
  if (token !== ADMIN_TOKEN && userId !== ADMIN_USER_ID) {
    return res.status(403).json({ error: 'Acceso restringido al administrador' });
  }

  const ACTIVE_WINDOW_MS = 5 * 60 * 1000;
  const now = Date.now();

  try {
    if (useMockDb || !pool) {
      const users = mockDb.users
        .filter(u => u.role !== 'admin')
        .map(u => {
          const lastMs = u.last_active_at ? new Date(u.last_active_at).getTime() : 0;
          return {
            id: u.id,
            name: u.name,
            email: u.email,
            role: u.role || 'owner',
            points: u.points || 0,
            streak: u.streak || 0,
            monthly_income: Number(u.monthly_income || 0),
            last_active_at: u.last_active_at || u.created_at,
            total_session_seconds: Number(u.total_session_seconds || 0),
            is_active_now: lastMs > 0 && (now - lastMs) <= ACTIVE_WINDOW_MS,
            expenses_count: mockDb.expenses.filter(e => e.user_id === u.id).length,
            missions_count: mockDb.savings_missions.filter(m => m.user_id === u.id).length,
            habits_count: mockDb.habits.filter(h => h.user_id === u.id).length,
          };
        });
      return res.json({
        summary: {
          total_users: users.length,
          active_now_count: users.filter(u => u.is_active_now).length,
          total_session_seconds: users.reduce((s, u) => s + u.total_session_seconds, 0),
          total_expenses_count: users.reduce((s, u) => s + u.expenses_count, 0),
          total_missions_count: users.reduce((s, u) => s + u.missions_count, 0),
        },
        users,
      });
    }

    const usersRes = await pool.query(`
      SELECT
        u.id,
        u.name,
        u.email,
        u.role,
        u.points,
        u.streak,
        u.monthly_income,
        COALESCE(u.last_active_at, u.created_at) AS last_active_at,
        COALESCE(u.total_session_seconds, 0) AS total_session_seconds,
        (SELECT COUNT(*)::int FROM expenses e WHERE e.user_id = u.id) AS expenses_count,
        (SELECT COUNT(*)::int FROM savings_missions m WHERE m.user_id = u.id) AS missions_count,
        (SELECT COUNT(*)::int FROM habits h WHERE h.user_id = u.id) AS habits_count
      FROM users u
      WHERE COALESCE(u.role, 'owner') <> 'admin'
      ORDER BY COALESCE(u.last_active_at, u.created_at) DESC
    `);

    const users = usersRes.rows.map(u => {
      const lastMs = u.last_active_at ? new Date(u.last_active_at).getTime() : 0;
      return {
        ...u,
        monthly_income: Number(u.monthly_income || 0),
        total_session_seconds: Number(u.total_session_seconds || 0),
        is_active_now: lastMs > 0 && (now - lastMs) <= ACTIVE_WINDOW_MS,
      };
    });

    return res.json({
      summary: {
        total_users: users.length,
        active_now_count: users.filter(u => u.is_active_now).length,
        total_session_seconds: users.reduce((s, u) => s + u.total_session_seconds, 0),
        total_expenses_count: users.reduce((s, u) => s + u.expenses_count, 0),
        total_missions_count: users.reduce((s, u) => s + u.missions_count, 0),
      },
      users,
    });
  } catch (err) {
    console.error('Error consultando panel admin:', err.message);
    return res.status(500).json({ error: 'Error cargando datos del panel administrador' });
  }
});

app.get('/', (req, res) => {
  res.json({
    app: 'Salvia Finanzas API',
    status: 'ok',
    database: useMockDb ? 'mock_in_memory' : 'postgres_neon',
    serverless: !!process.env.VERCEL,
    health: '/api/health',
  });
});

app.get('/api/health', async (req, res) => {
  if (useMockDb || !pool) {
    return res.json({
      status: 'ok',
      database: 'mock_in_memory',
      db_connected: false,
      serverless: !!process.env.VERCEL,
    });
  }

  try {
    const ping = await pool.query('SELECT NOW() AS db_time');
    return res.json({
      status: 'ok',
      database: 'postgres_neon',
      db_connected: true,
      db_time: ping.rows[0].db_time,
      serverless: !!process.env.VERCEL,
    });
  } catch (err) {
    return res.status(503).json({
      status: 'degraded',
      database: 'postgres_neon',
      db_connected: false,
      error: err.message,
      serverless: !!process.env.VERCEL,
    });
  }
});

// Si no está corriendo como Serverless Function en Vercel, iniciar servidor HTTP
if (!process.env.VERCEL) {
  app.listen(PORT, () => {
    console.log(`🍁 Servidor rústico de finanzas corriendo en http://localhost:${PORT}`);
  });
}

module.exports = app;
