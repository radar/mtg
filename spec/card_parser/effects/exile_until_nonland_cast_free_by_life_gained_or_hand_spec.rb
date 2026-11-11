# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Exile cards from the top of your library until you exile a nonland card. You may cast that card without paying its mana cost if the spell's mana value is less than or equal to the amount of life you gained this turn. Otherwise, put it into your hand." do
  include_context "two player game"

  let(:text) do
    "Parsed Life Exiler {2}{R}{W}\nCreature — Giant\n" \
      "At the beginning of your end step, if you gained life this turn, exile cards from the top of your library until you exile a nonland card. " \
      "You may cast that card without paying its mana cost if the spell's mana value is less than or equal to the amount of life you gained this turn. Otherwise, put it into your hand.\n4/4\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedLifeExiler)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  before { go_to_main_phase! }

  let!(:exiler) { ResolvePermanent("Parsed Life Exiler", owner: p1) }

  def end_step!
    game.notify!(Magic::Events::BeginningOfEndStep.new(active_player: p1))
    game.settle!
  end

  def library_top(*cards)
    p1.library.to_a.each { p1.library.remove(_1) }
    cards.reverse.each { p1.library.add(_1) }
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "does nothing if you didn't gain life this turn" do
    top = p1.library.first
    end_step!

    expect(top.zone).to be_library
  end

  it "offers a free cast when the nonland card's mana value is at most the life gained" do
    forest = Card("Forest", owner: p1)
    bears = Card("Grizzly Bears", owner: p1)
    library_top(forest, bears)
    p1.gain_life(3)
    end_step!

    expect(forest.zone).to be_exile
    game.resolve_choice!
    game.stack.resolve!

    expect(p1.creatures.map(&:name)).to include("Grizzly Bears")
  end

  it "puts the card into your hand when you decline the cast" do
    bears = Card("Grizzly Bears", owner: p1)
    library_top(bears)
    p1.gain_life(3)
    end_step!
    game.skip_choice!

    expect(p1.hand.cards).to include(bears)
  end

  it "puts a card that costs too much into your hand without a choice" do
    bears = Card("Grizzly Bears", owner: p1)
    library_top(bears)
    p1.gain_life(1)
    end_step!

    expect(game.choices).to be_empty
    expect(p1.hand.cards).to include(bears)
  end
end
