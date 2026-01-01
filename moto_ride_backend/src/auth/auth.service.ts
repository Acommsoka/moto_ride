import { Injectable, UnauthorizedException } from '@nestjs/common';
import { UsersService } from '../users/users.service'; // Note: no 'User' type here, import from service
import { JwtService } from '@nestjs/jwt';
import * as bcrypt from 'bcrypt';

@Injectable()
export class AuthService {
    constructor(
        private usersService: UsersService,
        private jwtService: JwtService,
    ) { }

    async register(email: string, password: string, role: string): Promise<any> {
        const validRoles = ['admin', 'driver', 'client', 'government'];
        if (!validRoles.includes(role)) {
            throw new UnauthorizedException('Invalid role provided');
        }
        const hashedPassword = await bcrypt.hash(password, 10);
        const user = await this.usersService.create({ email, password: hashedPassword, role: role as 'admin' | 'driver' | 'client' | 'government' });
        return { message: 'User created', userId: user.id };
    }

    async validateUser(email: string, pass: string): Promise<any> {
        const user = await this.usersService.findOne(email);
        if (user && await bcrypt.compare(pass, user.password)) {
            const { password, ...result } = user;
            return result;
        }
        return null;
    }

    async login(user: any) {
        const payload = { email: user.email, sub: user.id, role: user.role };
        return {
            access_token: this.jwtService.sign(payload),
        };
    }
}