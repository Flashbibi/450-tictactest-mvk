package ch.bbw.m450.tictactoe.players;

import java.nio.charset.StandardCharsets;
import java.util.Scanner;

import ch.bbw.m450.tictactoe.TicTacToeMain;
import ch.bbw.m450.tictactoe.TicTacToePlayer;

/**
 * Simple human-player taking input from stdin.
 */
public class HumanPlayer implements TicTacToePlayer {

	// one scanner for all moves: a new scanner per move loses the input the previous one has already buffered
	private final Scanner scanner = new Scanner(System.in, StandardCharsets.UTF_8);

	@Override
	public int play(Stone[] board, Stone colorToPlay) {
		System.out.println(TicTacToeMain.toString(board) + "where to put the next " + colorToPlay + "? (0-8): ");
		// Hotfix 1.7.1 (Fehler F2): Eine ungültige Eingabe beendete früher das ganze Spiel. Jetzt fragt das Spiel
		// nochmals. Die Eingabe wird nicht ausgegeben, damit Steuerzeichen das Terminal nicht verändern
		while (true) {
			var input = scanner.nextLine().strip();
			if (input.matches("[0-8]") && board[Integer.parseInt(input)] == null) {
				return Integer.parseInt(input);
			}
			System.out.println("please type the number of a free field (0-8): ");
		}
	}
}
