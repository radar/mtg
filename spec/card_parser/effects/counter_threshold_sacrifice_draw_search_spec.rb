# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Whenever a player casts a noncreature spell, put a collection counter on ~. Then if there are three or more collection counters on it, sacrifice it. If you do, draw a card, then you may search your library for a Plains card, put it onto the battlefield tapped, then shuffle." do
  include_context "two player game"

  let(:text) do
    "Parsed Levy {1}{W}\nEnchantment\n" \
      "Whenever a player casts a noncreature spell, put a collection counter on ~. Then if there are three or more collection counters on it, sacrifice it. If you do, draw a card, then you may search your library for a Plains card, put it onto the battlefield tapped, then shuffle.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedLevy)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:levy) { ResolvePermanent("Parsed Levy") }

  def cast_noncreature
    spell = Card("Lightning Bolt", owner: p1)
    p1.hand.add(spell)
    p1.add_mana(red: 1)
    action = cast_action(player: p1, card: spell)
    action.targeting(p2)
    action.pay_mana(red: 1)
    game.take_action(action)
    game.settle!
    game.stack.resolve!
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "puts a collection counter on it for a noncreature spell" do
    cast_noncreature

    expect(levy.counters.of_type(Magic::Counters::CollectionCounter).count).to eq(1)
  end

  it "ignores creature spells" do
    bears = Card("Grizzly Bears", owner: p1)
    p1.hand.add(bears)
    p1.add_mana(green: 2)
    p1.cast(card: bears) { |a| a.pay_mana(generic: { green: 1 }, green: 1) }
    game.settle!

    expect(levy.counters.of_type(Magic::Counters::CollectionCounter).count).to eq(0)
  end

  it "sacrifices itself on the third counter and fetches a Plains" do
    plains = Card("Plains", owner: p1)
    p1.library.add(plains)
    2.times { levy.add_counter("collection") }
    cast_noncreature

    expect(p1.graveyard.cards.map(&:name)).to include("Parsed Levy")
    expect(game.choices.last).to be_a(Magic::Choice::SearchLibrary)
    game.resolve_choice!(targets: [plains])
    expect(game.battlefield.cards.map(&:name)).to include("Plains")
  end
end
