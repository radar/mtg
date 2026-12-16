# frozen_string_literal: true

require "spec_helper"

RSpec.describe "At the beginning of your first main phase, you may discard a card. If you do, exile the top two cards of your library, then choose one of them. You may play that card this turn." do
  include_context "two player game"
  let(:on_the_draw) { true }

  let(:text) do
    "Parsed Thrasher {1}{R}\nCreature — Lizard Wizard\n" \
      "At the beginning of your first main phase, you may discard a card. If you do, " \
      "exile the top two cards of your library, then choose one of them. You may play that card this turn.\n2/2\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedThrasher)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  let!(:thrasher) { ResolvePermanent("Parsed Thrasher", owner: p1) }

  def start_main
    go_to_main_phase!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "discards, exiles two cards, and lets only the chosen one be played" do
    # The draw step takes the top card first; the next two are the ones exiled.
    first, second = p1.library.cards[1, 2]
    start_main
    game.resolve_choice!
    game.resolve_choice!(card: p1.hand.cards.first)
    game.settle!
    game.resolve_choice!(target: first)
    game.settle!

    expect(game.exile.cards).to include(first, second)
    expect(game.play_permissions.permits?(first, p1)).to be_truthy
    expect(game.play_permissions.permits?(second, p1)).to be_falsey
  end

  it "does nothing when the discard is declined" do
    start_main
    game.skip_choice!
    game.settle!

    expect(game.exile.cards).to be_empty
  end
end
