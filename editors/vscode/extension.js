'use strict'

const {install} = require('./core/editor')
const {create} = require('./adapter')

module.exports = {activate: context => install(context, create())}
