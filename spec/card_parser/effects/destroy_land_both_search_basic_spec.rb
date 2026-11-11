# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"{2}, {T}, Sacrifice ~: Destroy target nonbasic land an opponent controls. That land's controller may search their library for a basic land card, put it onto the battlefield, then shuffle. You may search your library for a basic land card, put it onto the battlefield, then shuffle.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Demolition Yard\nLand\n{T}: Add {C}.\n{2}, {T}, Sacrifice this land: Destroy target nonbasic land an opponent controls. That land's controller may search their library for a basic land card, put it onto the battlefield, then shuffle. You may search your library for a basic land card, put it onto the battlefield, then shuffle.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedDemolitionYard)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  let!(:yard) { ResolvePermanent("Parsed Demolition Yard", owner: p1) }
  let!(:gate) { ResolvePermanent("Azorius Guildgate", owner: p2) }
  let(:ability) { yard.activated_abilities.last }

  def activate
    p1.add_mana(red: 2)
    p1.activate_ability(ability:) { _1.pay_mana(generic: { red: 2 }).targeting(gate) }
    game.stack.resolve!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "targets only nonbasic lands an opponent controls" do
    forest = ResolvePermanent("Forest", owner: p2)
    mine = ResolvePermanent("Azorius Guildgate", owner: p1)

    expect(ability.valid_targets?(gate)).to eq(true)
    expect(ability.valid_targets?(forest)).to eq(false)
    expect(ability.valid_targets?(mine)).to eq(false)
  end

  it "destroys the land; both players may fetch an untapped basic land" do
    activate

    expect(p2.graveyard.cards.map(&:name)).to include("Azorius Guildgate")
    expect(p1.graveyard.cards.map(&:name)).to include("Parsed Demolition Yard")

    expect(game.choices.map(&:chooser)).to contain_exactly(p1, p2)
    game.resolve_choice! # p1 chooses to search
    mine = game.choices.first
    expect(mine).to be_a(Magic::Choice::SearchLibrary)
    expect(mine.chooser).to eq(p1)
    game.resolve_choice!(targets: [mine.choices.first])
    theirs = game.choices.first
    expect(theirs.chooser).to eq(p2)
    game.resolve_choice!(targets: [theirs.choices.first])

    [p1, p2].each do |player|
      expect(player.lands.size).to eq(1)
      expect(player.lands.first).to be_basic_land
      expect(player.lands.first).to be_untapped
    end
  end

  it "lets the activating player decline their own search" do
    activate
    game.skip_choice!
    game.skip_choice!

    expect(game.choices).to be_empty
    expect(p1.lands).to be_empty
    expect(p2.lands).to be_empty
  end
end
