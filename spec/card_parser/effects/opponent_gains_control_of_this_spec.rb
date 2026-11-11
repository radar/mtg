# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"{1}, {T}, Remove a wish counter from ~: Search your library for a card, put it into your hand, then shuffle. An opponent gains control of ~. Activate only during your turn.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Wish Talisman {1}\nArtifact\nThis artifact enters with three wish counters on it.\n{1}, {T}, Remove a wish counter from this artifact: Search your library for a card, put it into your hand, then shuffle. An opponent gains control of this artifact. Activate only during your turn.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedWishTalisman)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  let!(:talisman) { ResolvePermanent("Parsed Wish Talisman", owner: p1) }
  let(:wishes) { talisman.counters.of_type(Magic::Counters::Wish).count }

  def wish(player)
    player.add_mana(red: 1)
    player.activate_ability(ability: talisman.activated_abilities.first) { _1.pay_mana(generic: { red: 1 }) }
    game.stack.resolve!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "enters with three wish counters" do
    expect(wishes).to eq(3)
  end

  it "tutors any card, removes a wish counter, and hands control to the opponent" do
    wanted = p1.library.cards.last
    wish(p1)
    game.resolve_choice!(targets: [wanted])

    expect(p1.hand.cards).to include(wanted)
    expect(wishes).to eq(2)
    expect(talisman).to be_tapped
    expect(talisman.controller).to eq(p2)
  end

  it "still changes control when nothing is found" do
    wish(p1)
    game.skip_choice!

    expect(talisman.controller).to eq(p2)
  end

  it "can't be activated during an opponent's turn" do
    wish(p1)
    game.skip_choice!
    talisman.untap!

    expect { wish(p2) }.to raise_error(Magic::IllegalAction)
    expect(wishes).to eq(2)
  end

  it "lets the new controller use it on their turn" do
    wish(p1)
    game.skip_choice!
    talisman.untap!
    game.next_turn

    wish(p2)
    game.skip_choice!
    expect(wishes).to eq(1)
    expect(talisman.controller).to eq(p1)
  end
end
