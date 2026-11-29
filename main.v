import db.pg
import os
import time

@[table: 'customers']
struct Customer {
    id        i64     @[primary]
    full_name ?string
    email     ?string
    phone     string
    created   time.Time
}

fn env_or(name string, def string) string {
    v := os.getenv(name)
    return if v == '' { def } else { v }
}

fn main() {
    db := pg.connect(pg.Config{
        host: env_or('DBHOST', 'localhost')
        port: env_or('DBPORT', '5432').int()
        user: os.getenv('DBUSER')
        password: os.getenv('DBPASSWD')
        dbname: os.getenv('DBNAME')
    })!

    defer {
        db.close() or {}
    }

    customers := sql db {
        select from Customer order by created desc limit 1
    }!

    if customers.len == 0 {
        println('No customers found')
        return
    }

    c := customers[0]
    println('ID:        ${c.id}')
    println('Name:      ${c.full_name or { 'N/A' }}')
    println('Email:     ${c.email or { 'N/A' }}')
    println('Phone:     ${c.phone}')
    println('Created:   ${c.created.str()}')
}
