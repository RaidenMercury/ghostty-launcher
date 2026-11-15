import { Component, ErrorInfo, ReactNode } from 'react';
import { AlertTriangle, X } from 'lucide-react';

interface ModalErrorBoundaryProps {
  children: ReactNode;
  onReset?: () => void;
  fallbackTitle?: string;
}

interface ModalErrorBoundaryState {
  hasError: boolean;
  errorMessage: string;
}

export class ModalErrorBoundary extends Component<
  ModalErrorBoundaryProps,
  ModalErrorBoundaryState
> {
  state: ModalErrorBoundaryState = {
    hasError: false,
    errorMessage: '',
  };

  static getDerivedStateFromError(error: Error): ModalErrorBoundaryState {
    return {
      hasError: true,
      errorMessage: error?.message || 'Error inesperado al renderizar el panel.',
    };
  }

  componentDidCatch(error: Error, info: ErrorInfo) {
    console.error('[ModalErrorBoundary] Render error captured:', error, info);
  }

  private handleDismiss = () => {
    this.setState({ hasError: false, errorMessage: '' });
    this.props.onReset?.();
  };

  render() {
    if (!this.state.hasError) {
      return this.props.children;
    }

    return (
      <div className="fixed inset-0 z-[110] flex items-center justify-center overlay-scrim p-4">
        <div className="w-full max-w-md workbench-panel border-red-500/35 p-6 text-ghost-50">
          <div className="flex items-start justify-between gap-3 mb-3">
            <div className="flex items-center gap-2.5">
              <AlertTriangle className="w-5 h-5 text-red-400 shrink-0" />
              <h3 className="text-sm font-semibold">
                {this.props.fallbackTitle || 'Error en la ventana'}
              </h3>
            </div>
            <button
              type="button"
              onClick={this.handleDismiss}
              className="p-1.5 rounded-control text-ghost-400 hover:text-ghost-50 hover:bg-white/10 transition-colors"
              aria-label="Cerrar"
            >
              <X className="w-4 h-4" />
            </button>
          </div>
          <p className="text-xs text-ghost-300 mb-4 break-words">
            {this.state.errorMessage}
          </p>
          <div className="flex justify-end">
            <button
              type="button"
              onClick={this.handleDismiss}
              className="px-4 py-1.5 btn-ghost text-xs font-medium"
            >
              Cerrar
            </button>
          </div>
        </div>
      </div>
    );
  }
}
