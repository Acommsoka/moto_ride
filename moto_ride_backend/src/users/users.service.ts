import { Injectable } from '@nestjs/common';
import { v4 as uuidv4 } from 'uuid';

export type User = {
    id: string;
    email: string;
    password: string; // hashed
    role: 'admin' | 'driver' | 'client' | 'government';
};

@Injectable()
export class UsersService {
    private readonly users: User[] = [
        // Mock users - delete in production
        {
            id: uuidv4(),
            email: 'admin@example.com',
            password: 'hashed_password_here', // We'll hash in auth
            role: 'admin',
        },
    ];

    async findOne(email: string): Promise<User | undefined> {
        return this.users.find(user => user.email === email);
    }

    async create(user: Partial<User>): Promise<User> {
        const newUser = { id: uuidv4(), ...user } as User;
        this.users.push(newUser);
        return newUser;
    }
}