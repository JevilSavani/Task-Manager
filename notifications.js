/**
 * ==============================================================================
 * CLASS COMMENTS: EVENT-DRIVEN NOTIFICATION SERVICE
 * Course: Web Frameworks (Sem 5)
 * Practical: Asynchronous Event Emitters & Containerization
 * Description: Implements decoupled asynchronous event-driven task notifications
 *              using Node.js EventEmitter.
 * ==============================================================================
 */

import { EventEmitter } from 'node:events'

export const taskEvents = new EventEmitter()

taskEvents.on('task-created', ({ title, createdAt, assignedUser }) => {
  const handlerTimestamp = new Date().toISOString()

  console.log(
    `[notification] task-created handler executed at ${handlerTimestamp}: ` +
      `Task "${title}" created at ${createdAt.toISOString()} and assigned to ${assignedUser}`,
  )
})
