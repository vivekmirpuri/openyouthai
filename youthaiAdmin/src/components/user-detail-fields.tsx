import { CheckCircle, XCircle } from 'lucide-react';
import * as React from 'react';

export const DataField = ({ label, value }: { label: string; value: React.ReactNode }) => (
    <div className="grid grid-cols-2 gap-2 text-sm">
        <dt className="font-medium text-muted-foreground">{label}</dt>
        <dd className="text-foreground">{value}</dd>
    </div>
);

export const BooleanField = ({ label, value }: { label: string, value?: boolean }) => {
    const displayValue = typeof value === 'boolean' ? (value ? 'Sí' : 'No') : 'N/A';
    const Icon = typeof value === 'boolean' ? (value ? CheckCircle : XCircle) : null;
    const iconColor = typeof value === 'boolean' ? (value ? 'text-green-500' : 'text-red-500') : 'text-muted-foreground';

    return (
        <div className="grid grid-cols-2 gap-2 text-sm">
            <dt className="font-medium text-muted-foreground">{label}</dt>
            <dd className="flex items-center gap-2 text-foreground">
                {Icon && <Icon className={`h-4 w-4 ${iconColor}`} />}
                <span>{displayValue}</span>
            </dd>
        </div>
    );
};
